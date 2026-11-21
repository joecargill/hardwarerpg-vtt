module Item::Armorable
  extend ActiveSupport::Concern

  ARMOR_KINDS = %w[ base bonus ].freeze
  ARMOR_VALUE_RANGE = (1..3).freeze
  ARMOR_OPTIONS = [
    [ "1 Armor", "1" ],
    [ "2 Armor", "2" ],
    [ "3 Armor", "3" ],
    [ "+1 Armor", "+1" ],
    [ "+2 Armor", "+2" ],
    [ "+3 Armor", "+3" ]
  ].freeze

  included do
    scope :with_armor, -> { where.not(armor_value: nil) }

    validates :armor_kind, inclusion: { in: ARMOR_KINDS }, allow_nil: true
    validates :armor_value, numericality: { only_integer: true, in: ARMOR_VALUE_RANGE },
              if: -> { armor_kind.present? || armor_value.present? }
    validate :armor_kind_and_value_paired
    validate :condition_cannot_have_armor
  end

  def armor?
    armor_kind.present? && armor_value.present?
  end

  def base_armor?
    armor_kind == "base"
  end

  def bonus_armor?
    armor_kind == "bonus"
  end

  def armor_option
    return nil unless armor?

    base_armor? ? armor_value.to_s : "+#{armor_value}"
  end

  def armor_option=(value)
    if value.blank?
      self.armor_kind = nil
      self.armor_value = nil
      return
    end

    raw = value.to_s.strip
    case raw
    when /\A([1-3])\z/
      self.armor_kind = "base"
      self.armor_value = Regexp.last_match(1).to_i
    when /\A\+([1-3])\z/
      self.armor_kind = "bonus"
      self.armor_value = Regexp.last_match(1).to_i
    else
      self.armor_kind = raw
      self.armor_value = nil
    end
  end

  def armor_short_label
    return nil unless armor?

    base_armor? ? armor_value.to_s : "+#{armor_value}"
  end

  def armor_label
    return nil unless armor?

    "#{armor_short_label} Armor"
  end

  private
    def armor_kind_and_value_paired
      if armor_value.present? && armor_kind.blank?
        errors.add(:armor_kind, "must be set when armor value is provided")
      elsif armor_kind.present? && armor_value.nil?
        errors.add(:armor_value, "must be set when armor kind is provided")
      end
    end

    def condition_cannot_have_armor
      return unless condition? && (armor_kind.present? || armor_value.present?)

      errors.add(:base, "#{condition_label} cannot have armor")
    end
end
