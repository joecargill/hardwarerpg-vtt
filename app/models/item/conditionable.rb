module Item::Conditionable
  extend ActiveSupport::Concern

  CONDITION_KINDS = %w[ wound strain ].freeze
  CONDITION_VALUE_RANGE = (1..12).freeze
  RECOVERY_POINTS_PER_WEEK = 7
  RECOVERY_TREATMENTS = %w[ home hospital therapy ].freeze
  TREATMENT_COSTS = { "home" => 0, "hospital" => 200, "therapy" => 100 }.freeze
  TREATMENT_LABELS = { "home" => "Home", "hospital" => "Hospital", "therapy" => "Rehab" }.freeze

  WOUND_SOURCES = %w[ gunshot cutting crushing ].freeze
  STRAIN_SOURCES = %w[ stress ].freeze
  CONDITION_SOURCES = (WOUND_SOURCES + STRAIN_SOURCES).freeze
  CONDITION_SOURCE_LABELS = {
    "gunshot" => "Gunshot",
    "cutting" => "Cutting",
    "crushing" => "Crushing",
    "stress" => "Stress"
  }.freeze

  WOUND_TABLE = [
    {
      range: 1..1,
      tier: "Superficial",
      effect: "Flesh wound. You stabilise after catching your breath for a turn.",
      injuries: { "gunshot" => "Grazed", "cutting" => "Shallow cut", "crushing" => "Bruised" }
    },
    {
      range: 2..3,
      tier: "Minor",
      effect: "Impaired until you rest for a few minutes.",
      injuries: { "gunshot" => "Clean through", "cutting" => "Deep laceration", "crushing" => "Hairline fracture" }
    },
    {
      range: 4..5,
      tier: "Serious",
      effect: "Deprived until you rest for a few hours.",
      injuries: { "gunshot" => "Lodged projectile", "cutting" => "Heavy blood loss", "crushing" => "Internal bleeding" }
    },
    {
      range: 6..7,
      tier: "Major",
      effect: "A limb is hamstrung. Impaired until you recover from your injury.",
      injuries: { "gunshot" => "Shattered bone", "cutting" => "Severed muscle", "crushing" => "Broken bone" }
    },
    {
      range: 8..9,
      tier: "Critical",
      effect: "A limb is missing or useless. Unable to wield bulky items, and difficulty moving reduces speed by half.",
      injuries: { "gunshot" => "Destroyed limb", "cutting" => "Severed limb", "crushing" => "Mangled limb" }
    },
    {
      range: 10..12,
      tier: "Lethal",
      effect: "Sustained a mortal wound. Until fully recovered, you die upon failing another Critical Damage save.",
      injuries: { "gunshot" => "Massive hole", "cutting" => "Eviscerated", "crushing" => "Shattered skull" }
    }
  ].freeze

  STRAIN_TABLE = [
    {
      range: 1..1,
      tier: "Superficial",
      effect: "Agitated. No lasting effects.",
      injuries: { "stress" => "Overstimulated" }
    },
    {
      range: 2..3,
      tier: "Minor",
      effect: "Buffer reduced by 1 until you rest for a few hours.",
      injuries: { "stress" => "Hypersensitivity" }
    },
    {
      range: 4..5,
      tier: "Serious",
      effect: "One random cyberware or hack is damaged and unusable until repaired. If none available, take 1d4 damage to BOD without inflicting Critical Damage.",
      injuries: { "stress" => "Synaptic shock" }
    },
    {
      range: 6..7,
      tier: "Major",
      effect: "Deprived until you get a full night of sleep.",
      injuries: { "stress" => "Burnout" }
    },
    {
      range: 8..9,
      tier: "Critical",
      effect: "Out of action, and catatonic in one hour without intervention.",
      injuries: { "stress" => "Dissociation" }
    },
    {
      range: 10..12,
      tier: "Lethal",
      effect: "You enter a violent paranoia or rage, treating everyone as hostile. Attack the nearest target with an Edge until stopped.",
      injuries: { "stress" => "Psychotic break" }
    }
  ].freeze

  included do
    scope :conditions, -> { where.not(condition_kind: nil) }
    scope :wounds, -> { where(condition_kind: "wound") }
    scope :strains, -> { where(condition_kind: "strain") }

    before_validation :normalize_condition_source
    before_validation :reset_recovery_progress_for_non_conditions

    validates :condition_kind, inclusion: { in: CONDITION_KINDS }, allow_nil: true
    validates :condition_value, numericality: { only_integer: true, in: CONDITION_VALUE_RANGE }, if: :condition?
    validates :condition_value, absence: true, unless: :condition?
    validates :condition_source, inclusion: { in: WOUND_SOURCES }, if: :wound?
    validates :condition_source, inclusion: { in: STRAIN_SOURCES }, if: :strain?
    validates :condition_source, absence: true, unless: :condition?
    validates :recovery_progress, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

    validate :condition_only_in_character_pack
    validate :condition_cannot_be_petty_or_bulky
    validate :condition_cannot_have_die
    validate :condition_cannot_have_description
  end

  class_methods do
    def condition_table_payload(kind)
      table = kind.to_s == "strain" ? STRAIN_TABLE : WOUND_TABLE
      table.map do |row|
        {
          min: row[:range].min,
          max: row[:range].max,
          tier: row[:tier],
          effect: row[:effect],
          injuries: row[:injuries]
        }
      end
    end
  end

  def condition?
    condition_kind.present?
  end

  def wound?
    condition_kind == "wound"
  end

  def strain?
    condition_kind == "strain"
  end

  def condition_label
    condition_kind&.capitalize
  end

  def condition_source_label
    CONDITION_SOURCE_LABELS[condition_source] || condition_source.to_s.capitalize
  end

  def condition_tier
    condition_table_row&.dig(:tier)
  end

  def condition_injury
    row = condition_table_row
    return nil unless row

    row[:injuries][condition_source]
  end

  def condition_effect
    condition_table_row&.dig(:effect)
  end

  def recovery_points_required
    condition? ? condition_value.to_i * RECOVERY_POINTS_PER_WEEK : 0
  end

  def recovery_points_remaining
    [ recovery_points_required - recovery_progress.to_i, 0 ].max
  end

  def recovery_rate_for(treatment)
    mode = treatment.to_s
    return RECOVERY_POINTS_PER_WEEK if wound? && mode == "hospital"
    return RECOVERY_POINTS_PER_WEEK if strain? && mode == "therapy"

    1
  end

  def recovery_days_remaining(treatment = "home")
    return 0 unless condition?

    (recovery_points_remaining.to_f / recovery_rate_for(treatment)).ceil
  end

  def recovery_progress_percent
    return 0 if recovery_points_required.zero?

    ((recovery_progress.to_f / recovery_points_required) * 100).round.clamp(0, 100)
  end

  def recovery_remaining_label(treatment = "home")
    days = recovery_days_remaining(treatment)
    return "0d" if days <= 0

    if treatment.to_s == "home" || (wound? && treatment.to_s == "therapy") || (strain? && treatment.to_s == "hospital")
      weeks, rem_days = days.divmod(RECOVERY_POINTS_PER_WEEK)
      if weeks.positive? && rem_days.positive?
        "#{weeks}w #{rem_days}d"
      elsif weeks.positive?
        "#{weeks}w"
      else
        "#{rem_days}d"
      end
    else
      "#{days}d"
    end
  end

  def advance_recovery!(days:, treatment: "home")
    raise ArgumentError, "Only Wounds and Strains track recovery" unless condition?

    step = days.to_i
    raise ArgumentError, "Days must be positive" if step <= 0

    new_progress = recovery_progress.to_i + (step * recovery_rate_for(treatment))
    if new_progress >= recovery_points_required
      destroy!
      true
    else
      update!(recovery_progress: new_progress)
      false
    end
  end

  def update_condition!(value: nil, source: nil)
    unless condition?
      errors.add(:base, "Only Wounds and Strains have a value")
      raise ActiveRecord::RecordInvalid, self
    end

    attributes = {}
    unless value.nil?
      attributes[:condition_value] = value
      if value.to_i >= CONDITION_VALUE_RANGE.min
        max_progress = [ value.to_i * RECOVERY_POINTS_PER_WEEK - 1, 0 ].max
        attributes[:recovery_progress] = max_progress if recovery_progress.to_i > max_progress
      end
    end
    attributes[:condition_source] = source unless source.nil? || strain?
    update!(attributes)
  end

  def update_condition_value!(value)
    update_condition!(value: value)
  end

  def adjust_condition_value!(delta)
    unless condition?
      errors.add(:base, "Only Wounds and Strains have a value")
      raise ActiveRecord::RecordInvalid, self
    end

    new_value = (condition_value.to_i + delta.to_i).clamp(CONDITION_VALUE_RANGE.min, CONDITION_VALUE_RANGE.max)
    update_condition!(value: new_value)
  end

  private
    def normalize_condition_source
      return unless condition?

      if strain?
        self.condition_source = "stress"
      elsif condition_source.present?
        self.condition_source = condition_source.to_s.strip.downcase
      end
    end

    def reset_recovery_progress_for_non_conditions
      self.recovery_progress = 0 unless condition?
    end

    def condition_table_row
      return nil unless condition? && condition_value.present?

      table = strain? ? STRAIN_TABLE : WOUND_TABLE
      clamped = condition_value.to_i.clamp(CONDITION_VALUE_RANGE.min, CONDITION_VALUE_RANGE.max)
      table.find { |row| row[:range].cover?(clamped) }
    end

    def condition_only_in_character_pack
      return unless condition? && container.present? && !container.character_pack?

      errors.add(:base, "#{condition_label} can only be added to a character inventory")
    end

    def condition_cannot_be_petty_or_bulky
      return unless condition?

      errors.add(:base, "#{condition_label} cannot be petty or bulky") if petty? || bulky?
    end

    def condition_cannot_have_die
      return unless condition? && die_sides.present?

      errors.add(:base, "#{condition_label} cannot have a die")
    end

    def condition_cannot_have_description
      return unless condition? && description.present?

      errors.add(:base, "#{condition_label} cannot have a description")
    end
end
