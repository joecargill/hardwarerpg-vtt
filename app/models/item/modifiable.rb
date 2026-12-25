module Item::Modifiable
  extend ActiveSupport::Concern

  MODIFIER_ATTRIBUTES = %w[ agility body control ].freeze
  MODIFIER_ATTRIBUTE_LABELS = {
    "agility" => "AGL",
    "body" => "BOD",
    "control" => "CTL"
  }.freeze
  MODIFIER_KINDS = %w[ delta set ].freeze
  DELTA_RANGE = (-18..18).freeze
  SET_RANGE = (1..30).freeze
  CYBERWARE_CTL_COST_RANGE = (-10..18).freeze
  DEFAULT_CYBERWARE_CTL_COST = 1

  AttributeModifierEntry = Data.define(:attribute, :kind, :value, :option, :label)

  included do
    MODIFIER_ATTRIBUTES.each do |attr|
      validates :"#{attr}_modifier_kind", inclusion: { in: MODIFIER_KINDS }, allow_nil: true
      validates :"#{attr}_modifier_value", numericality: { only_integer: true }, allow_nil: true
    end

    validates :cyberware_ctl_cost,
              numericality: { only_integer: true, in: CYBERWARE_CTL_COST_RANGE },
              allow_nil: true

    validate :attribute_modifier_fields_paired_and_in_range
    validate :condition_cannot_have_attribute_modifiers
    validate :attribute_modifiers_only_for_cyberware
    validate :cyberware_ctl_cost_only_for_cyberware
  end

  MODIFIER_ATTRIBUTES.each do |attr|
    define_method(:"#{attr}_modifier_option") do
      return nil unless attribute_modifier?(attr)

      kind = public_send(:"#{attr}_modifier_kind")
      value = public_send(:"#{attr}_modifier_value")
      if kind == "set"
        "=#{value}"
      else
        value.positive? ? "+#{value}" : value.to_s
      end
    end

    define_method(:"#{attr}_modifier_option=") do |value|
      assign_attribute_modifier_option(attr, value)
    end
  end

  def attribute_modifier?(attr)
    attr_name = attr.to_s
    MODIFIER_ATTRIBUTES.include?(attr_name) &&
      public_send(:"#{attr_name}_modifier_kind").present? &&
      public_send(:"#{attr_name}_modifier_value").present?
  end

  def has_attribute_modifiers?
    MODIFIER_ATTRIBUTES.any? { |attr| attribute_modifier?(attr) }
  end

  def attribute_modifier_entries
    MODIFIER_ATTRIBUTES.filter_map do |attr|
      next unless attribute_modifier?(attr)

      kind = public_send(:"#{attr}_modifier_kind")
      value = public_send(:"#{attr}_modifier_value")
      short_label = MODIFIER_ATTRIBUTE_LABELS.fetch(attr)
      label = if kind == "set"
        "Max #{short_label} #{value}"
      else
        signed = value.positive? ? "+#{value}" : value.to_s
        "#{signed} #{short_label}"
      end

      AttributeModifierEntry.new(
        attribute: attr,
        kind: kind,
        value: value,
        option: public_send(:"#{attr}_modifier_option"),
        label: label
      )
    end
  end

  def attribute_modifier_label
    attribute_modifier_entries.map(&:label).join(", ").presence
  end

  def effective_cyberware_ctl_cost
    return 0 unless cyberware?
    return cyberware_ctl_cost unless cyberware_ctl_cost.nil?

    cosmetic = @pending_cyberware_subtypes_assigned ? @pending_cyberware_subtypes.include?("cosmetic") : cyberware_cosmetic?
    cosmetic ? 0 : DEFAULT_CYBERWARE_CTL_COST
  end

  def custom_cyberware_ctl_cost?
    cyberware? && effective_cyberware_ctl_cost != DEFAULT_CYBERWARE_CTL_COST
  end

  def cyberware_ctl_cost_label
    return nil unless cyberware?

    cost = effective_cyberware_ctl_cost
    return nil if cost == DEFAULT_CYBERWARE_CTL_COST

    "#{cost} CTL Cost"
  end

  private
    def assign_attribute_modifier_option(attr, value)
      if value.blank?
        public_send(:"#{attr}_modifier_kind=", nil)
        public_send(:"#{attr}_modifier_value=", nil)
        return
      end

      raw = value.to_s.strip
      case raw
      when /\A\+([1-9]\d*)\z/
        public_send(:"#{attr}_modifier_kind=", "delta")
        public_send(:"#{attr}_modifier_value=", Regexp.last_match(1).to_i)
      when /\A-([1-9]\d*)\z/
        public_send(:"#{attr}_modifier_kind=", "delta")
        public_send(:"#{attr}_modifier_value=", -Regexp.last_match(1).to_i)
      when /\A=?([1-9]\d*)\z/
        public_send(:"#{attr}_modifier_kind=", "set")
        public_send(:"#{attr}_modifier_value=", Regexp.last_match(1).to_i)
      else
        public_send(:"#{attr}_modifier_kind=", raw)
        public_send(:"#{attr}_modifier_value=", nil)
      end
    end

    def clear_attribute_modifier_fields
      MODIFIER_ATTRIBUTES.each do |attr|
        public_send(:"#{attr}_modifier_kind=", nil)
        public_send(:"#{attr}_modifier_value=", nil)
      end
    end

    def attribute_modifier_fields_paired_and_in_range
      MODIFIER_ATTRIBUTES.each do |attr|
        kind = public_send(:"#{attr}_modifier_kind")
        value = public_send(:"#{attr}_modifier_value")
        next if kind.blank? && value.nil?

        label = MODIFIER_ATTRIBUTE_LABELS.fetch(attr)
        if kind.blank?
          errors.add(:"#{attr}_modifier_kind", "must be set when #{label} modifier value is provided")
        elsif value.nil?
          errors.add(:"#{attr}_modifier_value", "must be set when #{label} modifier kind is provided")
        elsif kind == "delta" && (value.zero? || !DELTA_RANGE.include?(value))
          errors.add(:"#{attr}_modifier_value", "for #{label} adjustment must be a non-zero integer between #{DELTA_RANGE.min} and #{DELTA_RANGE.max}")
        elsif kind == "set" && !SET_RANGE.include?(value)
          errors.add(:"#{attr}_modifier_value", "for #{label} max must be between #{SET_RANGE.min} and #{SET_RANGE.max}")
        end
      end
    end

    def condition_cannot_have_attribute_modifiers
      return unless pack_bound? && (has_attribute_modifiers_raw? || cyberware_ctl_cost.present?)

      errors.add(:base, "#{entry_label} cannot have attribute modifiers")
    end

    def attribute_modifiers_only_for_cyberware
      return if cyberware? || pack_bound? || !has_attribute_modifiers_raw?

      errors.add(:base, "Attribute modifiers are only supported on cyberware items")
    end

    def cyberware_ctl_cost_only_for_cyberware
      return if cyberware? || cyberware_ctl_cost.nil?

      errors.add(:cyberware_ctl_cost, "is only supported on cyberware items")
    end

    def has_attribute_modifiers_raw?
      MODIFIER_ATTRIBUTES.any? do |attr|
        public_send(:"#{attr}_modifier_kind").present? || public_send(:"#{attr}_modifier_value").present?
      end
    end
end
