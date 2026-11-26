module Item::Conditionable
  extend ActiveSupport::Concern

  CONDITION_KINDS = %w[ wound strain ].freeze
  CONDITION_VALUE_RANGE = (1..12).freeze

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

    validates :condition_kind, inclusion: { in: CONDITION_KINDS }, allow_nil: true
    validates :condition_value, numericality: { only_integer: true, in: CONDITION_VALUE_RANGE }, if: :condition?
    validates :condition_value, absence: true, unless: :condition?
    validates :condition_source, inclusion: { in: WOUND_SOURCES }, if: :wound?
    validates :condition_source, inclusion: { in: STRAIN_SOURCES }, if: :strain?
    validates :condition_source, absence: true, unless: :condition?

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

  def update_condition!(value: nil, source: nil)
    unless condition?
      errors.add(:base, "Only Wounds and Strains have a value")
      raise ActiveRecord::RecordInvalid, self
    end

    attributes = {}
    attributes[:condition_value] = value unless value.nil?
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
    update!(condition_value: new_value)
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
