class Item < ApplicationRecord
  include Item::Movable
  include Item::Trashable
  include Item::Conditionable
  include Item::Fatigable
  include Item::Protectable
  include Item::Usable
  include Item::Taggable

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
  CYBERWARE_SUBTYPES = %w[ utility weapon protection trigger ].freeze
  CYBERWARE_SUBTYPE_LABELS = {
    "utility" => "Utility",
    "weapon" => "Weapon",
    "protection" => "Protection",
    "trigger" => "Trigger"
  }.freeze
  DIE_SIDES = [ 4, 6, 8, 10, 12 ].freeze
  DIE_OPTIONS = DIE_SIDES.map { |sides| [ "d#{sides}", sides ] }.freeze
  UNCHANGED = Object.new.freeze

  belongs_to :party, touch: true
  belongs_to :container, optional: true, touch: true

  scope :slotted, -> { where(petty: false).where.not(slot_position: nil) }
  scope :petty, -> { where(petty: true) }

  before_validation :normalize_item_category_and_exclusivity, prepend: true
  before_validation :normalize_description
  before_validation :clear_bulky_if_cyberware_container

  validates :name, presence: true, length: { maximum: 120 }
  validates :container, presence: true, unless: :trashed?
  validates :description, length: { maximum: 1000 }, allow_nil: true
  validates :die_sides, inclusion: { in: DIE_SIDES }, allow_nil: true
  validates :trigger_die_sides, inclusion: { in: DIE_SIDES }, allow_nil: true
  validates :trigger_effect, length: { maximum: 1000 }, allow_nil: true
  validates :item_category, inclusion: { in: CATEGORIES }, unless: :pack_bound?
  validates :item_category, absence: true, if: :pack_bound?
  validate :slot_within_container_capacity
  validate :no_slot_overlap_in_container
  validate :petty_only_in_supported_container
  validate :petty_cannot_be_bulky
  validate :petty_category_must_be_gear_or_consumable
  validate :only_cyberware_in_cyberware_container
  validate :cyberware_install_requires_positive_max_control
  validate :condition_cannot_have_trigger
  validate :valid_item_category_and_exclusivity
  validate :active_slotted_item_has_position

  def pack_bound?
    condition? || fatigue?
  end

  def entry_label
    fatigue? ? "Fatigue" : condition_label
  end

  def display_name
    return "Fatigue" if fatigue?

    condition? ? "#{condition_label} (#{condition_value})" : name
  end

  def source_label
    if container.present?
      container.owner_type == "Character" ? container.owner.name : container.display_label
    else
      trashed_from_label.presence || "Deleted container"
    end
  end

  def has_die?
    die_sides.present?
  end

  def die_label
    return nil unless die_sides.present?

    dual_wield? ? "d#{die_sides}+d#{die_sides}" : "d#{die_sides}"
  end

  def has_trigger?
    trigger_die_sides.present?
  end

  def trigger_die_label
    "d#{trigger_die_sides}" if trigger_die_sides.present?
  end

  def cyberware?
    !pack_bound? && item_category == "cyberware"
  end

  def installed_cyberware?
    active? && container&.character_cyberware? == true
  end

  def manageable_by?(other_user)
    return false if other_user.nil?
    return party.member?(other_user) if trashed?

    container&.manageable_by?(other_user) || false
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
      subtypes << "utility" if cyberware_utility?
      subtypes << "weapon" if die_sides.present?
      subtypes << "protection" if protection?
      subtypes << "trigger" if trigger_die_sides.present? || trigger_effect.present?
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

  def slot_size
    return 0 if petty?

    bulky? ? 2 : 1
  end

  def occupied_slots
    return [] if trashed? || petty? || slot_position.nil?

    (slot_position...(slot_position + slot_size)).to_a
  end

  def update_details!(
    name:,
    petty: UNCHANGED,
    bulky: UNCHANGED,
    dual_wield: UNCHANGED,
    description: UNCHANGED,
    item_category: UNCHANGED,
    armor_option: UNCHANGED,
    buffer_option: UNCHANGED,
    cyberware_subtypes: UNCHANGED,
    die_sides: UNCHANGED,
    trigger_die_sides: UNCHANGED,
    trigger_effect: UNCHANGED,
    uses: UNCHANGED,
    uses_max: UNCHANGED,
    tag_names: UNCHANGED
  )
    if pack_bound?
      errors.add(:base, "#{entry_label} cannot be renamed or edited")
      raise ActiveRecord::RecordInvalid, self
    end

    if trashed?
      errors.add(:base, "Trashed items cannot be edited")
      raise ActiveRecord::RecordInvalid, self
    end

    new_name = name.to_s.strip
    new_petty = (petty.equal?(UNCHANGED) || petty.nil?) ? self.petty? : (ActiveModel::Type::Boolean.new.cast(petty) == true)
    raw_bulky = if bulky.equal?(UNCHANGED) || bulky.nil?
      new_petty ? false : self.bulky?
    else
      ActiveModel::Type::Boolean.new.cast(bulky) == true
    end

    if new_petty && raw_bulky
      assign_attributes(name: new_name, petty: true, bulky: true)
      errors.add(:base, "An item cannot be both Bulky and Petty")
      raise ActiveRecord::RecordInvalid, self
    end

    new_bulky = container&.character_cyberware? ? false : raw_bulky

    attributes = { name: new_name, petty: new_petty, bulky: new_bulky }
    attributes[:dual_wield] = (ActiveModel::Type::Boolean.new.cast(dual_wield) == true) unless dual_wield.equal?(UNCHANGED)
    attributes[:description] = description unless description.equal?(UNCHANGED)
    attributes[:item_category] = item_category unless item_category.equal?(UNCHANGED)
    attributes[:cyberware_subtypes] = cyberware_subtypes unless cyberware_subtypes.equal?(UNCHANGED)
    attributes[:armor_option] = armor_option unless armor_option.equal?(UNCHANGED)
    attributes[:buffer_option] = buffer_option unless buffer_option.equal?(UNCHANGED)
    attributes[:die_sides] = die_sides.presence unless die_sides.equal?(UNCHANGED)
    attributes[:trigger_die_sides] = trigger_die_sides.presence unless trigger_die_sides.equal?(UNCHANGED)
    attributes[:trigger_effect] = trigger_effect unless trigger_effect.equal?(UNCHANGED)
    attributes[:uses_max] = uses_max.presence unless uses_max.equal?(UNCHANGED)
    if uses.equal?(UNCHANGED)
      if !uses_max.equal?(UNCHANGED) && uses_max.present? && self.uses.present? && self.uses > uses_max.to_i
        attributes[:uses] = uses_max.to_i
      end
    else
      attributes[:uses] = uses.presence
    end
    attributes[:tag_names] = tag_names unless tag_names.equal?(UNCHANGED)

    if active? && self.petty? && !new_petty
      needed_size = new_bulky ? 2 : 1
      unless container.has_space_for?(needed_size, excluding: self)
        assign_attributes(attributes)
        message = if needed_size == 2
          "Not enough space in #{container.display_label} to make this item bulky (needs 2 slots)"
        else
          "#{container.display_label} is full — cannot move item out of Petty"
        end
        errors.add(:base, message)
        raise ActiveRecord::RecordInvalid, self
      end

      transaction do
        resolved_slot = if new_bulky
          container.resolve_bulky_slot!(excluding: self)
        else
          container.first_available_slot(size: 1, excluding: self)
        end

        if resolved_slot.nil?
          assign_attributes(attributes)
          errors.add(:base, "#{container.display_label} is full — cannot move item out of Petty")
          raise ActiveRecord::RecordInvalid, self
        end

        update!(attributes.merge(petty: false, bulky: new_bulky, slot_position: resolved_slot))
      end
    elsif active? && !self.petty? && new_petty
      update!(attributes.merge(petty: true, bulky: false, slot_position: nil, tag_names: []))
    elsif active? && !new_petty && new_bulky && !self.bulky?
      unless container.has_space_for?(2, excluding: self)
        assign_attributes(attributes)
        errors.add(:base, "Not enough space in #{container.display_label} to make this item bulky (needs 2 slots)")
        raise ActiveRecord::RecordInvalid, self
      end

      transaction do
        current_pos = slot_position
        update_columns(slot_position: nil)
        resolved_slot = container.resolve_bulky_slot!(desired_slot: current_pos, excluding: self)
        update!(attributes.merge(bulky: true, slot_position: resolved_slot))
      rescue ActiveRecord::RecordInvalid
        self.slot_position = current_pos
        raise
      end
    else
      update!(attributes)
    end
  end

  private
    def normalize_item_category_and_exclusivity
      if pack_bound?
        self.item_category = nil
        self.cyberware_utility = false
        self.dual_wield = false
        self.trigger_die_sides = nil
        self.trigger_effect = nil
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
        self.die_sides = nil
        self.dual_wield = false
        self.uses = nil
        self.uses_max = nil
        self.cyberware_utility = false
      when "weapon", "hack"
        clear_protection_fields
        clear_trigger_fields
        self.uses = nil
        self.uses_max = nil
        self.cyberware_utility = false
        self.dual_wield = false if normalized_category == "hack"
      when "protection"
        clear_trigger_fields
        self.die_sides = nil
        self.dual_wield = false
        self.uses = nil
        self.uses_max = nil
        self.cyberware_utility = false
      when "consumable"
        clear_protection_fields
        clear_trigger_fields
        self.die_sides = nil
        self.dual_wield = false
        self.cyberware_utility = false
      when "cyberware"
        self.uses = nil
        self.uses_max = nil
        if @pending_cyberware_subtypes_assigned
          self.cyberware_utility = @pending_cyberware_subtypes.include?("utility")
          unless @pending_cyberware_subtypes.include?("weapon")
            self.die_sides = nil
            self.dual_wield = false
          end
          clear_protection_fields unless @pending_cyberware_subtypes.include?("protection")
          clear_trigger_fields unless @pending_cyberware_subtypes.include?("trigger")
        elsif !cyberware_utility? && die_sides.blank? && !protection? && !has_trigger?
          self.cyberware_utility = true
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

    def normalize_description
      self.description = description.to_s.strip.presence
      self.trigger_effect = trigger_effect.to_s.strip.presence
    end

    def clear_bulky_if_cyberware_container
      self.bulky = false if container&.character_cyberware?
    end

    def slot_within_container_capacity
      return if slot_position.nil? || container.nil?

      if slot_position.negative? || (slot_position + slot_size) > container.capacity
        if container.character_cyberware?
          errors.add(:base, "Could not install cyberware")
        else
          errors.add(:slot_position, "does not fit within #{container.display_label} (#{container.capacity} slots)")
        end
      end
    end

    def no_slot_overlap_in_container
      return if trashed? || petty? || slot_position.nil? || container.nil?

      occupied = container.occupied_slot_positions(excluding: self)
      if occupied_slots.any? { |pos| occupied.include?(pos) }
        errors.add(:slot_position, "overlaps another item in #{container.display_label}")
      end
    end

    def petty_only_in_supported_container
      return unless petty? && container.present? && !container.supports_petty?

      errors.add(:petty, "items cannot be stored in Installed Cyberware")
    end

    def petty_cannot_be_bulky
      return unless petty? && bulky?

      errors.add(:base, "An item cannot be both Bulky and Petty")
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

      if container.cyberware_control_exhausted?(excluding: self)
        errors.add(:base, "Cannot install cyberware when Max CTL is 0")
      end
    end

    def entering_cyberware_container?
      new_record? || container_id_was != container_id || trashed_at_was.present?
    end

    def condition_cannot_have_trigger
      return unless condition? && (trigger_die_sides.present? || trigger_effect.present?)

      errors.add(:base, "#{condition_label} cannot have a trigger")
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
        if subtypes.empty?
          errors.add(:base, "Select at least one Cyberware subtype (Utility, Weapon, Protection, or Trigger)")
        else
          errors.add(:die_sides, "must be selected for weapon cyberware") if subtypes.include?("weapon") && die_sides.blank?
          errors.add(:base, "Protection cyberware must grant Armor or Buffer") if subtypes.include?("protection") && !protection?
          if subtypes.include?("trigger")
            errors.add(:trigger_die_sides, "must be selected for trigger cyberware") if trigger_die_sides.blank?
            errors.add(:trigger_effect, "must be entered for trigger cyberware") if trigger_effect.blank?
          end
        end
      end
    end

    def active_slotted_item_has_position
      return if trashed? || petty?

      if slot_position.nil?
        errors.add(:slot_position, "can't be blank for active slotted items")
      end
    end
end
