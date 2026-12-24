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
    :superficial_only_completions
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

  def stamina_restorable?
    stamina < stamina_max
  end

  def short_rest!
    stamina_restored = false

    Item.transaction do
      if stamina_restorable?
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
      superficial_only_completions: []
    )
  end

  def nights_rest!
    fatigue_cleared = 0
    stamina_restored = false

    Item.transaction do
      fatigue_cleared = rest!
      pack.items.reset
      if stamina_restorable?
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
      superficial_only_completions: []
    )
  end

  def recover!(days:, treatment: "home", restore_attributes: false, rng: Random)
    days_count = Integer(days.to_s, 10)
    raise ArgumentError, "Days must be between 1 and #{MAX_RECOVERY_DAYS}" unless days_count.between?(1, MAX_RECOVERY_DAYS)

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
    completed_wound_cycle_severity = nil
    completed_strain_cycle_severity = nil
    improvement_results = []
    superficial_only_completions = []
    stamina_restored = false
    attributes_restored = false

    Item.transaction do
      self.gold -= creds_spent if creds_spent.positive?
      fatigue_cleared = rest!

      pack.items.active.conditions.order(:slot_position, :id).each do |condition|
        severity = condition.condition_value
        was_wound = condition.wound?
        next unless condition.advance_recovery!(days: days_count, treatment: normalized_treatment)

        if was_wound
          recovered_wounds << severity
        else
          recovered_strains << severity
        end
      end

      if recovered_wounds.any?
        cycle_peak = [ peak_recovered_wound_severity, *recovered_wounds ].compact.max
        if pack.items.active.wounds.none?
          completed_wound_cycle_severity = cycle_peak
          self.peak_recovered_wound_severity = nil
        else
          self.peak_recovered_wound_severity = cycle_peak
        end
      end

      if recovered_strains.any?
        cycle_peak = [ peak_recovered_strain_severity, *recovered_strains ].compact.max
        if pack.items.active.strains.none?
          completed_strain_cycle_severity = cycle_peak
          self.peak_recovered_strain_severity = nil
        else
          self.peak_recovered_strain_severity = cycle_peak
        end
      end

      pack.items.reset

      if stamina_restorable?
        self.stamina = stamina_max
        stamina_restored = true
      end

      if restore_attributes && damaged_attributes?
        self.body = body_max
        self.agility = agility_max
        self.control = max_stat("control")
        attributes_restored = true
      end

      save!

      [
        [ "wound", completed_wound_cycle_severity ],
        [ "strain", completed_strain_cycle_severity ]
      ].each do |kind, peak_severity|
        next if peak_severity.nil?

        if peak_severity >= Character::RecoveryImprovement::IMPROVEMENT_SEVERITY_RANGE.min
          improvement_results << Character::RecoveryImprovement.apply!(
            character: self,
            condition_kind: kind,
            severity: peak_severity,
            rng: rng
          )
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
      superficial_only_completions: superficial_only_completions
    )
  rescue ArgumentError => e
    if e.message.start_with?("invalid value for Integer")
      raise ArgumentError, "Days must be a valid integer"
    end
    raise
  end
end
