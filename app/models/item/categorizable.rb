module Item::Categorizable
  extend ActiveSupport::Concern

  CATEGORIES = %w[ gear weapon protection consumable cyberware hack ].freeze
  PETTY_CATEGORIES = %w[ gear consumable ].freeze
  CATEGORY_LABELS = {
    "gear" => "Gear",
    "weapon" => "Weapon",
    "protection" => "Protection",
    "consumable" => "Consumable",
    "cyberware" => "Cyberware",
    "hack" => "Hack"
  }.freeze
  CYBERWARE_SUBTYPES = %w[ weapon protection trigger cosmetic advanced ].freeze
  CYBERWARE_SUBTYPE_LABELS = {
    "weapon" => "Weapon",
    "protection" => "Protection",
    "trigger" => "Trigger",
    "cosmetic" => "Cosmetic",
    "advanced" => "Advanced"
  }.freeze

  included do
    before_validation :normalize_item_category_and_exclusivity, prepend: true

    validates :item_category, inclusion: { in: CATEGORIES }, unless: :pack_bound?
    validates :item_category, absence: true, if: :pack_bound?
    validate :petty_category_must_be_gear_or_consumable
    validate :only_cyberware_in_cyberware_container
    validate :cyberware_install_requires_positive_max_control
    validate :valid_item_category_and_exclusivity
  end

  def cyberware?
    !pack_bound? && item_category == "cyberware"
  end

  def installed_cyberware?
    active? && container&.character_cyberware? == true
  end

  def hack?
    !pack_bound? && item_category == "hack"
  end

  def cyberware_subtypes
    return [] unless cyberware?

    if @pending_cyberware_subtypes_assigned
      @pending_cyberware_subtypes
    else
      subtypes = []
      subtypes << "weapon" if die_sides.present?
      subtypes << "protection" if protection?
      subtypes << "trigger" if trigger_die_sides.present? || trigger_effect.present?
      subtypes << "cosmetic" if cyberware_cosmetic?
      subtypes << "advanced" if advanced_cyberware_configured?
      subtypes
    end
  end

  def cyberware_subtypes=(values)
    @pending_cyberware_subtypes_assigned = true
    @pending_cyberware_subtypes = Array(values)
      .map { |value| value.to_s.strip.downcase }
      .reject(&:blank?)
      .uniq
      .select { |value| CYBERWARE_SUBTYPES.include?(value) }
  end

  def category_label
    CATEGORY_LABELS[item_category] || item_category.to_s.titleize
  end

  def reload(*)
    @pending_cyberware_subtypes_assigned = false
    @pending_cyberware_subtypes = nil
    super
  end

  private
    def normalize_item_category_and_exclusivity
      if pack_bound?
        self.item_category = nil
        self.cyberware_cosmetic = false
        self.cyberware_ctl_cost = nil
        self.dual_wield = false
        self.trigger_die_sides = nil
        self.trigger_effect = nil
        clear_attribute_modifier_fields
        return
      end

      normalized_category = self[:item_category].to_s.strip.downcase.presence
      if normalized_category.nil?
        normalized_category = if armor_kind.present? || armor_value.present? || buffer_kind.present? || buffer_value.present?
          "protection"
        elsif die_sides.present?
          "weapon"
        elsif uses.present? || uses_max.present?
          "consumable"
        else
          "gear"
        end
      end
      self.item_category = normalized_category

      case normalized_category
      when "gear"
        clear_protection_fields
        clear_trigger_fields
        clear_attribute_modifier_fields
        self.die_sides = nil
        self.dual_wield = false
        self.uses = nil
        self.uses_max = nil
        self.cyberware_cosmetic = false
        self.cyberware_ctl_cost = nil
      when "weapon", "hack"
        clear_protection_fields
        clear_trigger_fields
        clear_attribute_modifier_fields
        self.uses = nil
        self.uses_max = nil
        self.cyberware_cosmetic = false
        self.cyberware_ctl_cost = nil
        self.dual_wield = false if normalized_category == "hack"
      when "protection"
        clear_trigger_fields
        clear_attribute_modifier_fields
        self.die_sides = nil
        self.dual_wield = false
        self.uses = nil
        self.uses_max = nil
        self.cyberware_cosmetic = false
        self.cyberware_ctl_cost = nil
      when "consumable"
        clear_protection_fields
        clear_trigger_fields
        clear_attribute_modifier_fields
        self.die_sides = nil
        self.dual_wield = false
        self.cyberware_cosmetic = false
        self.cyberware_ctl_cost = nil
      when "cyberware"
        self.uses = nil
        self.uses_max = nil
        if @pending_cyberware_subtypes_assigned
          self.cyberware_cosmetic = @pending_cyberware_subtypes.include?("cosmetic")
          unless @pending_cyberware_subtypes.include?("weapon")
            self.die_sides = nil
            self.dual_wield = false
          end
          clear_protection_fields unless @pending_cyberware_subtypes.include?("protection")
          clear_trigger_fields unless @pending_cyberware_subtypes.include?("trigger")
          unless @pending_cyberware_subtypes.include?("advanced")
            clear_attribute_modifier_fields
            self.cyberware_ctl_cost = cyberware_cosmetic? ? 0 : Item::Modifiable::DEFAULT_CYBERWARE_CTL_COST
          end
        end
        if cyberware_ctl_cost.nil?
          self.cyberware_ctl_cost = cyberware_cosmetic? ? 0 : Item::Modifiable::DEFAULT_CYBERWARE_CTL_COST
        end
      end

      self.dual_wield = false if die_sides.blank?
    end

    def clear_protection_fields
      self.armor_kind = nil
      self.armor_value = nil
      self.buffer_kind = nil
      self.buffer_value = nil
    end

    def clear_trigger_fields
      self.trigger_die_sides = nil
      self.trigger_effect = nil
    end

    def petty_category_must_be_gear_or_consumable
      return unless petty? && !pack_bound?
      return if PETTY_CATEGORIES.include?(item_category)

      errors.add(:base, "Petty items can only be Gear or Consumable")
    end

    def only_cyberware_in_cyberware_container
      return unless container&.character_cyberware? && !cyberware?

      errors.add(:base, "Only Cyberware items can be placed in Installed Cyberware")
    end

    def cyberware_install_requires_positive_max_control
      return unless active? && container&.character_cyberware?
      return unless entering_cyberware_container?

      if container.cyberware_control_exhausted?(excluding: self, adding: self)
        remaining_ctl = container.owner.max_stat("control")
        message = if remaining_ctl <= 0
          "Cannot install cyberware when Max CTL is 0"
        else
          "Not enough Max CTL to install #{name} (costs #{effective_cyberware_ctl_cost}, #{remaining_ctl} remaining)"
        end
        errors.add(:base, message)
      end
    end

    def entering_cyberware_container?
      new_record? || container_id_was != container_id || trashed_at_was.present?
    end

    def valid_item_category_and_exclusivity
      return if pack_bound?

      case item_category
      when "weapon", "hack"
        errors.add(:die_sides, "must be selected for a #{category_label.downcase}") if die_sides.blank?
      when "protection"
        errors.add(:base, "Protection must grant Armor or Buffer") unless protection?
      when "consumable"
        errors.add(:uses_max, "must be set for a consumable") if uses_max.blank?
      when "cyberware"
        subtypes = cyberware_subtypes
        errors.add(:die_sides, "must be selected for weapon cyberware") if subtypes.include?("weapon") && die_sides.blank?
        errors.add(:base, "Protection cyberware must grant Armor or Buffer") if subtypes.include?("protection") && !protection?
        if subtypes.include?("trigger")
          errors.add(:trigger_die_sides, "must be selected for trigger cyberware") if trigger_die_sides.blank?
          errors.add(:trigger_effect, "must be entered for trigger cyberware") if trigger_effect.blank?
        end
        if subtypes.include?("cosmetic") && subtypes.include?("advanced")
          errors.add(:base, "Cyberware cannot be both Cosmetic and Advanced")
        end
        if subtypes.include?("advanced") && !advanced_cyberware_configured?
          errors.add(:base, "Advanced cyberware must set a custom Max CTL cost or an attribute modifier")
        end
      end
    end

    def advanced_cyberware_configured?
      has_attribute_modifiers? || (custom_cyberware_ctl_cost? && !(cyberware_cosmetic? && effective_cyberware_ctl_cost.zero?))
    end
end
