module Item::Protectable
  extend ActiveSupport::Concern

  PROTECTION_TYPES = %w[ armor buffer ].freeze
  PROTECTION_TYPE_LABELS = {
    "armor" => "Armor",
    "buffer" => "Buffer"
  }.freeze
  PROTECTION_KINDS = %w[ base bonus ].freeze
  PROTECTION_VALUE_RANGE = (1..3).freeze

  included do
    scope :with_protection, -> { where.not(protection_value: nil) }
    scope :with_armor, -> { where(protection_type: "armor").where.not(protection_value: nil) }
    scope :with_buffer, -> { where(protection_type: "buffer").where.not(protection_value: nil) }

    before_validation :normalize_equipped

    validates :protection_type, inclusion: { in: PROTECTION_TYPES }, allow_nil: true
    validates :protection_kind, inclusion: { in: PROTECTION_KINDS }, allow_nil: true
    validates :protection_value, numericality: { only_integer: true, in: PROTECTION_VALUE_RANGE },
              if: -> { protection_type.present? || protection_kind.present? || protection_value.present? }
    validate :protection_fields_paired
    validate :condition_cannot_have_protection
  end

  def protection?
    protection_type.present? && protection_kind.present? && protection_value.present?
  end

  def armor?
    protection? && protection_type == "armor"
  end

  def buffer?
    protection? && protection_type == "buffer"
  end

  def base_protection?
    protection_kind == "base"
  end

  def bonus_protection?
    protection_kind == "bonus"
  end

  def protection_type_label
    PROTECTION_TYPE_LABELS[protection_type] || protection_type.to_s.titleize
  end

  def protection_option
    return nil unless protection?

    base_protection? ? protection_value.to_s : "+#{protection_value}"
  end

  def protection_option=(value)
    if value.blank?
      self.protection_kind = nil
      self.protection_value = nil
      return
    end

    raw = value.to_s.strip
    case raw
    when /\A([1-3])\z/
      self.protection_kind = "base"
      self.protection_value = Regexp.last_match(1).to_i
    when /\A\+([1-3])\z/
      self.protection_kind = "bonus"
      self.protection_value = Regexp.last_match(1).to_i
    else
      self.protection_kind = raw
      self.protection_value = nil
    end
  end

  def protection_short_label
    return nil unless protection?

    base_protection? ? protection_value.to_s : "+#{protection_value}"
  end

  def protection_label
    return nil unless protection?

    "#{protection_short_label} #{protection_type_label}"
  end

  def equippable?
    active? && protection? && !cyberware? && container&.character_pack? == true
  end

  def always_equipped?
    active? && protection? && container&.character_cyberware? == true
  end

  def effectively_equipped?
    always_equipped? || (equippable? && equipped?)
  end

  def set_equipped!(value)
    return true if always_equipped?

    unless equippable?
      errors.add(:base, "Only protection items in a character's inventory can be equipped")
      raise ActiveRecord::RecordInvalid, self
    end

    update!(equipped: ActiveModel::Type::Boolean.new.cast(value) == true)
  end

  private
    def normalize_equipped
      if !protection? || trashed? || container&.party_storage? || (cyberware? && !container&.character_cyberware?)
        self.equipped = false
      elsif container&.character_cyberware?
        self.equipped = true
      elsif persisted? && container_id_changed?
        self.equipped = false
      end
    end

    def protection_fields_paired
      present_count = [ protection_type.present?, protection_kind.present?, protection_value.present? ].count(true)
      return if present_count == 0 || present_count == 3

      errors.add(:protection_type, "must be selected for protection") if protection_type.blank?
      errors.add(:protection_kind, "must be set when protection value is provided") if protection_kind.blank?
      errors.add(:protection_value, "must be set when protection kind is provided") if protection_value.nil?
    end

    def condition_cannot_have_protection
      return unless condition? && (protection_type.present? || protection_kind.present? || protection_value.present?)

      errors.add(:base, "#{condition_label} cannot have protection")
    end
end
