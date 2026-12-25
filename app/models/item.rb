class Item < ApplicationRecord
  include Item::Movable
  include Item::Trashable
  include Item::Conditionable
  include Item::Fatigable
  include Item::Protectable
  include Item::Usable
  include Item::Taggable
  include Item::Modifiable
  # Include last so normalize_item_category_and_exclusivity (prepend: true) runs before Protectable/Usable callbacks.
  include Item::Categorizable

  DIE_SIDES = [ 4, 6, 8, 10, 12 ].freeze
  DIE_OPTIONS = DIE_SIDES.map { |sides| [ "d#{sides}", sides ] }.freeze
  OPTIONAL_TRAIT_ATTRIBUTES = %i[
    description
    item_category
    cyberware_subtypes
    cyberware_ctl_cost
    body_modifier_option
    agility_modifier_option
    control_modifier_option
    armor_option
    buffer_option
    die_sides
    dual_wield
    trigger_die_sides
    trigger_effect
    uses
    uses_max
    tag_names
  ].freeze
  PRESENCE_ATTRIBUTES = %i[ die_sides trigger_die_sides uses uses_max cyberware_ctl_cost ].freeze

  def self.normalize_trait_attributes(attrs)
    OPTIONAL_TRAIT_ATTRIBUTES.each_with_object({}) do |key, result|
      next unless attrs.key?(key)

      value = attrs[key]
      result[key] = if key == :dual_wield
        ActiveModel::Type::Boolean.new.cast(value) == true
      elsif PRESENCE_ATTRIBUTES.include?(key)
        value.presence
      else
        value
      end
    end
  end

  belongs_to :party, touch: true
  belongs_to :container, optional: true, touch: true

  scope :slotted, -> { where(petty: false).where.not(slot_position: nil) }
  scope :petty, -> { where(petty: true) }

  before_validation :normalize_description
  before_validation :clear_bulky_if_cyberware_container

  validates :name, presence: true, length: { maximum: 120 }
  validates :container, presence: true, unless: :trashed?
  validates :description, length: { maximum: 1000 }, allow_nil: true
  validates :die_sides, inclusion: { in: DIE_SIDES }, allow_nil: true
  validates :trigger_die_sides, inclusion: { in: DIE_SIDES }, allow_nil: true
  validates :trigger_effect, length: { maximum: 1000 }, allow_nil: true
  validate :slot_within_container_capacity
  validate :no_slot_overlap_in_container
  validate :petty_only_in_supported_container
  validate :petty_cannot_be_bulky
  validate :condition_cannot_have_trigger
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

  def manageable_by?(other_user)
    return false if other_user.nil?
    return party.member?(other_user) if trashed?

    container&.manageable_by?(other_user) || false
  end

  def slot_size
    return 0 if petty?

    bulky? ? 2 : 1
  end

  def occupied_slots
    return [] if trashed? || petty? || slot_position.nil?

    (slot_position...(slot_position + slot_size)).to_a
  end

  def update_details!(attributes = {}, **keyword_attributes)
    if pack_bound?
      errors.add(:base, "#{entry_label} cannot be renamed or edited")
      raise ActiveRecord::RecordInvalid, self
    end

    if trashed?
      errors.add(:base, "Trashed items cannot be edited")
      raise ActiveRecord::RecordInvalid, self
    end

    attrs = attributes.to_h.symbolize_keys.merge(keyword_attributes)
    new_name = attrs[:name].to_s.strip
    new_petty = attrs[:petty].nil? ? self.petty? : (ActiveModel::Type::Boolean.new.cast(attrs[:petty]) == true)
    raw_bulky = if attrs[:bulky].nil?
      new_petty ? false : self.bulky?
    else
      ActiveModel::Type::Boolean.new.cast(attrs[:bulky]) == true
    end

    if new_petty && raw_bulky
      assign_attributes(name: new_name, petty: true, bulky: true)
      errors.add(:base, "An item cannot be both Bulky and Petty")
      raise ActiveRecord::RecordInvalid, self
    end

    new_bulky = container&.character_cyberware? ? false : raw_bulky

    detail_attributes = { name: new_name, petty: new_petty, bulky: new_bulky }.merge(Item.normalize_trait_attributes(attrs))
    if !attrs.key?(:uses) && attrs[:uses_max].present? && self.uses.present? && self.uses > attrs[:uses_max].to_i
      detail_attributes[:uses] = attrs[:uses_max].to_i
    end

    if active? && self.petty? && !new_petty
      needed_size = new_bulky ? 2 : 1
      unless container.has_space_for?(needed_size, excluding: self)
        assign_attributes(detail_attributes)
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
          assign_attributes(detail_attributes)
          errors.add(:base, "#{container.display_label} is full — cannot move item out of Petty")
          raise ActiveRecord::RecordInvalid, self
        end

        update!(detail_attributes.merge(petty: false, bulky: new_bulky, slot_position: resolved_slot))
      end
    elsif active? && !self.petty? && new_petty
      update!(detail_attributes.merge(petty: true, bulky: false, slot_position: nil, tag_names: []))
    elsif active? && !new_petty && new_bulky && !self.bulky?
      unless container.has_space_for?(2, excluding: self)
        assign_attributes(detail_attributes)
        errors.add(:base, "Not enough space in #{container.display_label} to make this item bulky (needs 2 slots)")
        raise ActiveRecord::RecordInvalid, self
      end

      transaction do
        current_pos = slot_position
        update_columns(slot_position: nil)
        resolved_slot = container.resolve_bulky_slot!(desired_slot: current_pos, excluding: self)
        update!(detail_attributes.merge(bulky: true, slot_position: resolved_slot))
      rescue ActiveRecord::RecordInvalid
        self.slot_position = current_pos
        raise
      end
    else
      update!(detail_attributes)
    end
  end

  private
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

    def condition_cannot_have_trigger
      return unless condition? && (trigger_die_sides.present? || trigger_effect.present?)

      errors.add(:base, "#{condition_label} cannot have a trigger")
    end

    def active_slotted_item_has_position
      return if trashed? || petty?

      if slot_position.nil?
        errors.add(:slot_position, "can't be blank for active slotted items")
      end
    end
end
