module Item::Protectable
  extend ActiveSupport::Concern

  ProtectionEntry = Data.define(:type, :kind, :value, :option, :label)

  PROTECTION_TYPES = %w[ armor buffer ].freeze
  PROTECTION_TYPE_LABELS = {
    "armor" => "Armor",
    "buffer" => "Buffer"
  }.freeze
  PROTECTION_KINDS = %w[ base bonus ].freeze
  PROTECTION_VALUE_RANGE = (1..3).freeze

  included do
    scope :with_armor, -> { where.not(armor_value: nil) }
    scope :with_buffer, -> { where.not(buffer_value: nil) }
    scope :with_protection, -> { where(arel_table[:armor_value].not_eq(nil).or(arel_table[:buffer_value].not_eq(nil))) }

    before_validation :normalize_equipped

    validates :armor_kind, inclusion: { in: PROTECTION_KINDS }, allow_nil: true
    validates :armor_value, numericality: { only_integer: true, in: PROTECTION_VALUE_RANGE },
              if: -> { armor_kind.present? || armor_value.present? }
    validates :buffer_kind, inclusion: { in: PROTECTION_KINDS }, allow_nil: true
    validates :buffer_value, numericality: { only_integer: true, in: PROTECTION_VALUE_RANGE },
              if: -> { buffer_kind.present? || buffer_value.present? }
    validate :protection_fields_paired
    validate :condition_cannot_have_protection
  end

  def protection?
    armor? || buffer?
  end

  def armor?
    armor_kind.present? && armor_value.present?
  end

  def buffer?
    buffer_kind.present? && buffer_value.present?
  end

  def base_armor?
    armor? && armor_kind == "base"
  end

  def bonus_armor?
    armor? && armor_kind == "bonus"
  end

  def base_buffer?
    buffer? && buffer_kind == "base"
  end

  def bonus_buffer?
    buffer? && buffer_kind == "bonus"
  end

  def armor_option
    return nil unless armor?

    base_armor? ? armor_value.to_s : "+#{armor_value}"
  end

  def armor_option=(value)
    assign_protection_option("armor", value)
  end

  def buffer_option
    return nil unless buffer?

    base_buffer? ? buffer_value.to_s : "+#{buffer_value}"
  end

  def buffer_option=(value)
    assign_protection_option("buffer", value)
  end

  def armor_label
    return nil unless armor?

    "#{armor_option} #{PROTECTION_TYPE_LABELS['armor']}"
  end

  def buffer_label
    return nil unless buffer?

    "#{buffer_option} #{PROTECTION_TYPE_LABELS['buffer']}"
  end

  def protection_entries
    entries = []
    entries << ProtectionEntry.new(type: "armor", kind: armor_kind, value: armor_value, option: armor_option, label: armor_label) if armor?
    entries << ProtectionEntry.new(type: "buffer", kind: buffer_kind, value: buffer_value, option: buffer_option, label: buffer_label) if buffer?
    entries
  end

  def protection_label
    protection_entries.map(&:label).join(", ").presence
  end

  def equippable?
    active? && (protection? || has_attribute_modifiers?) && !cyberware? && container&.character_pack? == true
  end

  def always_equipped?
    active? && (protection? || has_attribute_modifiers?) && container&.character_cyberware? == true
  end

  def effectively_equipped?
    always_equipped? || (equippable? && equipped?)
  end

  def set_equipped!(value)
    return true if always_equipped?

    unless equippable?
      errors.add(:base, "Only protection or stat-modifying items in a character's inventory can be equipped")
      raise ActiveRecord::RecordInvalid, self
    end

    update!(equipped: ActiveModel::Type::Boolean.new.cast(value) == true)
  end

  private
    def assign_protection_option(prefix, value)
      if value.blank?
        public_send(:"#{prefix}_kind=", nil)
        public_send(:"#{prefix}_value=", nil)
        return
      end

      raw = value.to_s.strip
      case raw
      when /\A([1-3])\z/
        public_send(:"#{prefix}_kind=", "base")
        public_send(:"#{prefix}_value=", Regexp.last_match(1).to_i)
      when /\A\+([1-3])\z/
        public_send(:"#{prefix}_kind=", "bonus")
        public_send(:"#{prefix}_value=", Regexp.last_match(1).to_i)
      else
        public_send(:"#{prefix}_kind=", raw)
        public_send(:"#{prefix}_value=", nil)
      end
    end

    def normalize_equipped
      if (!protection? && !has_attribute_modifiers?) || trashed? || container&.party_storage? || (cyberware? && !container&.character_cyberware?)
        self.equipped = false
      elsif container&.character_cyberware?
        self.equipped = true
      elsif persisted? && container_id_changed?
        self.equipped = false
      end
    end

    def protection_fields_paired
      PROTECTION_TYPES.each do |prefix|
        kind = public_send(:"#{prefix}_kind")
        value = public_send(:"#{prefix}_value")
        next if kind.present? == value.present?

        label = PROTECTION_TYPE_LABELS[prefix]
        errors.add(:"#{prefix}_kind", "must be set when #{label.downcase} value is provided") if kind.blank?
        errors.add(:"#{prefix}_value", "must be set when #{label.downcase} kind is provided") if value.nil?
      end
    end

    def condition_cannot_have_protection
      return unless pack_bound? && (armor_kind.present? || armor_value.present? || buffer_kind.present? || buffer_value.present?)

      errors.add(:base, "#{entry_label} cannot have protection")
    end
end
