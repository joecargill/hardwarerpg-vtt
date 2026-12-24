class Character::RecoveryImprovement
  IMPROVEMENT_SEVERITY_RANGE = (2..12).freeze

  Result = Data.define(
    :condition_kind,
    :severity,
    :tier,
    :condition_description,
    :check_dice_label,
    :rule_summary,
    :target_stat,
    :target_label,
    :attribute_selection_roll,
    :check_dice,
    :check_total,
    :increase_dice,
    :increase_total,
    :previous_value,
    :new_value,
    :outcome,
    :message
  ) do
    def target_stat_name
      target_stat == "stamina" ? "Max Stamina" : "Base #{target_label}"
    end

    def roll_summary
      parts = []
      parts << "Selected #{target_label} (rolled #{attribute_selection_roll})." if attribute_selection_roll.present?

      if outcome == :at_cap
        parts << "#{target_stat_name} is already #{previous_value}."
      else
        parts << "Rolled #{check_total} vs #{target_stat_name} #{previous_value}."
        parts << "Rolled +#{increase_total} on 1d6." if increase_total.present?
      end

      parts.join(" ")
    end

    def outcome_label
      case outcome
      when :increased
        "#{target_stat_name} increased to #{new_value}."
      when :at_cap
        "Already at maximum (#{Character::Stats::MAX_BASE_ATTRIBUTE})."
      else
        "No increase."
      end
    end
  end

  def self.tier_label(severity)
    case severity
    when 2..3 then "Minor"
    when 4..5 then "Serious"
    when 6..7 then "Major"
    when 8..9 then "Critical"
    else "Lethal"
    end
  end

  def self.rule_spec(condition_kind:, severity:)
    wound = condition_kind.to_s == "wound"

    case severity
    when 2..3
      {
        kind: :stamina,
        target_options: %w[ stamina ],
        check_dice_count: 1,
        increase_mode: :replace,
        summary: "Roll 1d6; if the total is higher than your Max Stamina, take the new result."
      }
    when 4..5
      if wound
        {
          kind: :attribute,
          target_options: %w[ body agility ],
          check_dice_count: 3,
          increase_mode: :plus_one,
          summary: "Roll 1d6 (1–3 BOD, 4–6 AGL). Roll 3d6; if higher than your Base attribute, increase it by 1 (max 18)."
        }
      else
        {
          kind: :attribute,
          target_options: %w[ control ],
          check_dice_count: 3,
          increase_mode: :plus_one,
          summary: "Roll 3d6; if the total is higher than your Base CTL, increase it by 1 (max 18)."
        }
      end
    when 6..7
      {
        kind: :stamina,
        target_options: %w[ stamina ],
        check_dice_count: 2,
        increase_mode: :replace,
        summary: "Roll 2d6; if the total is higher than your Max Stamina, take the new result."
      }
    when 8..9
      if wound
        {
          kind: :attribute,
          target_options: %w[ body agility ],
          check_dice_count: 3,
          increase_mode: :d6,
          summary: "Roll 1d6 (1–3 BOD, 4–6 AGL). Roll 3d6; if higher than your Base attribute, increase it by 1d6 (max 18)."
        }
      else
        {
          kind: :attribute,
          target_options: %w[ control ],
          check_dice_count: 3,
          increase_mode: :d6,
          summary: "Roll 3d6; if the total is higher than your Base CTL, increase it by 1d6 (max 18)."
        }
      end
    else
      {
        kind: :stamina,
        target_options: %w[ stamina ],
        check_dice_count: 3,
        increase_mode: :replace,
        summary: "Roll 3d6; if the total is higher than your Max Stamina, take the new result."
      }
    end
  end

  def self.apply!(character:, condition_kind:, severity:, condition_description: nil, rng: Random)
    kind = condition_kind.to_s
    raise ArgumentError, "Unknown condition kind: #{condition_kind}" unless Item::Conditionable::CONDITION_KINDS.include?(kind)

    sev = Integer(severity)
    raise ArgumentError, "Severity must be in #{IMPROVEMENT_SEVERITY_RANGE}" unless IMPROVEMENT_SEVERITY_RANGE.cover?(sev)

    spec = rule_spec(condition_kind: kind, severity: sev)
    selection_roll = nil
    target_stat = if spec[:target_options].size == 1
      spec[:target_options].first
    else
      selection_roll = rng.rand(1..6)
      selection_roll <= 3 ? "body" : "agility"
    end

    check_dice = Array.new(spec[:check_dice_count]) { rng.rand(1..6) }
    check_total = check_dice.sum

    increase_dice = []
    increase_total = nil
    if spec[:kind] == :attribute && spec[:increase_mode] == :d6
      current_base = character.base_stat(target_stat)
      if check_total > current_base && current_base < Character::Stats::MAX_BASE_ATTRIBUTE
        roll = rng.rand(1..6)
        increase_dice = [ roll ]
        increase_total = roll
      end
    end

    target_label = Character::Stats::STAT_LABELS.fetch(target_stat)
    previous_value = nil
    new_value = nil
    outcome = nil
    message = nil

    if spec[:kind] == :stamina
      previous_value = character.stamina_max
      if check_total > previous_value
        _, new_value = character.apply_stamina_max_improvement!(check_total)
        outcome = :increased
        message = "Max Stamina increased from #{previous_value} to #{new_value}."
      else
        new_value = previous_value
        outcome = :no_increase
        message = "Rolled #{check_total} vs Max Stamina #{previous_value} — no increase."
      end
    else
      previous_value = character.base_stat(target_stat)
      if previous_value >= Character::Stats::MAX_BASE_ATTRIBUTE
        new_value = previous_value
        outcome = :at_cap
        message = "Base #{target_label} is already at maximum (#{Character::Stats::MAX_BASE_ATTRIBUTE})."
      elsif check_total > previous_value
        delta = spec[:increase_mode] == :plus_one ? 1 : increase_total.to_i
        _, new_value = character.apply_base_attribute_improvement!(target_stat, delta)
        outcome = :increased
        message = "Base #{target_label} increased from #{previous_value} to #{new_value}."
      else
        new_value = previous_value
        outcome = :no_increase
        message = "Rolled #{check_total} vs Base #{target_label} #{previous_value} — no increase."
      end
    end

    Result.new(
      condition_kind: kind,
      severity: sev,
      tier: tier_label(sev),
      condition_description: condition_description,
      check_dice_label: "#{spec[:check_dice_count]}d6",
      rule_summary: spec[:summary],
      target_stat: target_stat,
      target_label: target_label,
      attribute_selection_roll: selection_roll,
      check_dice: check_dice,
      check_total: check_total,
      increase_dice: increase_dice,
      increase_total: increase_total,
      previous_value: previous_value,
      new_value: new_value,
      outcome: outcome,
      message: message
    )
  end
end
