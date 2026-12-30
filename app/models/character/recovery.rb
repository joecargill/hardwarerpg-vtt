module Character::Recovery
  extend ActiveSupport::Concern

  MAX_RECOVERY_DAYS = 365

  RecoveryResult = Data.define(
    :mode,
    :days,
    :treatment,
    :fatigue_cleared,
    :stamina_restored,
    :attributes_restored,
    :creds_spent,
    :recovered_wounds,
    :recovered_strains,
    :completed_wound_cycle_severity,
    :completed_strain_cycle_severity,
    :improvement_results,
    :superficial_only_completions,
    :deprived
  )

  included do
    validates :peak_recovered_wound_severity,
              allow_nil: true,
              numericality: { only_integer: true, in: Item::Conditionable::CONDITION_VALUE_RANGE }
    validates :peak_recovered_strain_severity,
              allow_nil: true,
              numericality: { only_integer: true, in: Item::Conditionable::CONDITION_VALUE_RANGE }
  end

  def active_wounds
    active_conditions.select(&:wound?)
  end

  def active_strains
    active_conditions.select(&:strain?)
  end

  def active_conditions
    return [] if pack.nil?

    if pack.items.loaded?
      pack.items.select { |item| item.active? && item.condition? }.sort_by { |item| item.slot_position || 0 }
    else
      pack.items.active.conditions.order(:slot_position, :id).to_a
    end
  end

  def damaged_attributes?
    Character::Stats::ATTRIBUTES.any? { |stat| effective_stat(stat) < max_stat(stat) }
  end

  def damaged_attribute_changes
    Character::Stats::ATTRIBUTES.filter_map do |stat|
      current_val = effective_stat(stat)
      max_val = max_stat(stat)
      next unless current_val < max_val

      {
        stat: stat,
        label: Character::Stats::STAT_LABELS.fetch(stat),
        from: current_val,
        to: max_val
      }
    end
  end

  def stamina_restorable?
    stamina < stamina_max
  end

  def short_rest!
    stamina_restored = false

    Item.transaction do
      if !recovery_blocked_by_deprivation? && stamina_restorable?
        update!(stamina: stamina_max)
        stamina_restored = true
      end
    end

    Character::Recovery::RecoveryResult.new(
      mode: "short_rest",
      days: 0,
      treatment: "home",
      fatigue_cleared: 0,
      stamina_restored: stamina_restored,
      attributes_restored: false,
      creds_spent: 0,
      recovered_wounds: [],
      recovered_strains: [],
      completed_wound_cycle_severity: nil,
      completed_strain_cycle_severity: nil,
      improvement_results: [],
      superficial_only_completions: [],
      deprived: deprived?
    )
  end

  def nights_rest!
    fatigue_cleared = 0
    stamina_restored = false

    Item.transaction do
      fatigue_cleared = recovery_blocked_by_deprivation? ? 0 : rest!
      pack.items.reset
      if !recovery_blocked_by_deprivation? && stamina_restorable?
        update!(stamina: stamina_max)
        stamina_restored = true
      end
    end

    Character::Recovery::RecoveryResult.new(
      mode: "nights_rest",
      days: 1,
      treatment: "home",
      fatigue_cleared: fatigue_cleared,
      stamina_restored: stamina_restored,
      attributes_restored: false,
      creds_spent: 0,
      recovered_wounds: [],
      recovered_strains: [],
      completed_wound_cycle_severity: nil,
      completed_strain_cycle_severity: nil,
      improvement_results: [],
      superficial_only_completions: [],
      deprived: deprived?
    )
  end

  def recover!(days:, treatment: "home", rng: Random)
    days_count = Integer(days.to_s, 10)
    raise ArgumentError, "Days must be between 1 and #{MAX_RECOVERY_DAYS}" unless days_count.between?(1, MAX_RECOVERY_DAYS)

    should_restore_attributes = days_count >= Item::Conditionable::RECOVERY_POINTS_PER_WEEK

    normalized_treatment = treatment.to_s
    unless Item::Conditionable::RECOVERY_TREATMENTS.include?(normalized_treatment)
      raise ArgumentError, "Unknown treatment: #{treatment}"
    end

    cost = days_count * Item::Conditionable::TREATMENT_COSTS.fetch(normalized_treatment)
    creds_spent = 0

    if cost.positive?
      if gold < cost
        label = Item::Conditionable::TREATMENT_LABELS.fetch(normalized_treatment)
        errors.add(:base, "Not enough creds for #{days_count} #{'day'.pluralize(days_count)} in #{label} (needs #{cost} creds, have #{gold} creds)")
        raise ActiveRecord::RecordInvalid, self
      end
      creds_spent = cost
    end

    fatigue_cleared = 0
    recovered_wounds = []
    recovered_strains = []
    recovered_wound_scars = []
    recovered_strain_scars = []
    completed_wound_cycle_severity = nil
    completed_strain_cycle_severity = nil
    improvement_results = []
    completed_wound_scar = nil
    completed_strain_scar = nil
    superficial_only_completions = []
    stamina_restored = false
    attributes_restored = false

    Item.transaction do
      self.gold -= creds_spent if creds_spent.positive?
      fatigue_cleared = recovery_blocked_by_deprivation? ? 0 : rest!

      conditions = pack.items.active.conditions.to_a.sort_by do |condition|
        [ condition.recovery_days_remaining(normalized_treatment), condition.created_at, condition.id ]
      end

      conditions.each do |condition|
        severity = condition.condition_value
        was_wound = condition.wound?
        source = condition.condition_source
        scar_description = "#{condition.condition_source_label}: #{condition.condition_injury}"
        next unless condition.advance_recovery!(days: days_count, treatment: normalized_treatment)

        scar = if severity >= Character::RecoveryImprovement::IMPROVEMENT_SEVERITY_RANGE.min
          scars.create!(
            condition_kind: was_wound ? "wound" : "strain",
            condition_source: source,
            description: scar_description
          )
        end

        if was_wound
          recovered_wounds << severity
          recovered_wound_scars << { severity: severity, scar: scar } if scar
        else
          recovered_strains << severity
          recovered_strain_scars << { severity: severity, scar: scar } if scar
        end
      end

      if recovered_wounds.any?
        best_new = recovered_wound_scars.max_by { |entry| entry[:severity] }
        if peak_recovered_wound_severity.nil? || (best_new && best_new[:severity] > peak_recovered_wound_severity)
          cycle_peak = best_new ? best_new[:severity] : recovered_wounds.max
          cycle_peak_scar = best_new&.dig(:scar)
        else
          cycle_peak = peak_recovered_wound_severity
          cycle_peak_scar = peak_recovered_wound_scar
        end

        if pack.items.active.wounds.none?
          completed_wound_cycle_severity = cycle_peak
          completed_wound_scar = cycle_peak_scar
          self.peak_recovered_wound_severity = nil
          self.peak_recovered_wound_scar = nil
        else
          self.peak_recovered_wound_severity = cycle_peak
          self.peak_recovered_wound_scar = cycle_peak_scar
        end
      end

      if recovered_strains.any?
        best_new = recovered_strain_scars.max_by { |entry| entry[:severity] }
        if peak_recovered_strain_severity.nil? || (best_new && best_new[:severity] > peak_recovered_strain_severity)
          cycle_peak = best_new ? best_new[:severity] : recovered_strains.max
          cycle_peak_scar = best_new&.dig(:scar)
        else
          cycle_peak = peak_recovered_strain_severity
          cycle_peak_scar = peak_recovered_strain_scar
        end

        if pack.items.active.strains.none?
          completed_strain_cycle_severity = cycle_peak
          completed_strain_scar = cycle_peak_scar
          self.peak_recovered_strain_severity = nil
          self.peak_recovered_strain_scar = nil
        else
          self.peak_recovered_strain_severity = cycle_peak
          self.peak_recovered_strain_scar = cycle_peak_scar
        end
      end

      pack.items.reset

      if !recovery_blocked_by_deprivation? && stamina_restorable?
        self.stamina = stamina_max
        stamina_restored = true
      end

      if should_restore_attributes && !recovery_blocked_by_deprivation? && damaged_attributes?
        self.body = max_stat("body")
        self.agility = max_stat("agility")
        self.control = max_stat("control")
        attributes_restored = true
      end

      save!

      [
        [ "wound", completed_wound_cycle_severity, completed_wound_scar ],
        [ "strain", completed_strain_cycle_severity, completed_strain_scar ]
      ].each do |kind, peak_severity, peak_scar|
        next if peak_severity.nil?

        if peak_severity >= Character::RecoveryImprovement::IMPROVEMENT_SEVERITY_RANGE.min
          result = Character::RecoveryImprovement.apply!(
            character: self,
            condition_kind: kind,
            severity: peak_severity,
            condition_description: peak_scar&.description,
            rng: rng
          )
          if result.outcome == :increased && peak_scar.present?
            actual_delta = result.new_value - result.previous_value
            peak_scar.record_stat_gain!(stat: result.target_stat, delta: actual_delta) if actual_delta != 0
          end
          improvement_results << result
        else
          superficial_only_completions << kind
        end
      end

      party.touch
    end

    Character::Recovery::RecoveryResult.new(
      mode: "extended",
      days: days_count,
      treatment: normalized_treatment,
      fatigue_cleared: fatigue_cleared,
      stamina_restored: stamina_restored,
      attributes_restored: attributes_restored,
      creds_spent: creds_spent,
      recovered_wounds: recovered_wounds,
      recovered_strains: recovered_strains,
      completed_wound_cycle_severity: completed_wound_cycle_severity,
      completed_strain_cycle_severity: completed_strain_cycle_severity,
      improvement_results: improvement_results,
      superficial_only_completions: superficial_only_completions,
      deprived: deprived?
    )
  rescue ArgumentError => e
    if e.message.start_with?("invalid value for Integer")
      raise ArgumentError, "Days must be a valid integer"
    end
    raise
  end
end
