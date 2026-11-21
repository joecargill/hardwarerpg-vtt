class Item < ApplicationRecord
  include Item::Movable
  include Item::Trashable
  include Item::Armorable
  include Item::Usable
  include Item::Taggable

  CONDITION_KINDS = %w[ wound strain ].freeze
  CONDITION_VALUE_RANGE = (1..12).freeze
  CATEGORIES = %w[ gear weapon armor consumable ].freeze
  CATEGORY_LABELS = {
    "gear" => "Gear",
    "weapon" => "Weapon",
    "armor" => "Armor",
    "consumable" => "Consumable"
  }.freeze
  DIE_SIDES = [ 4, 6, 8, 10, 12 ].freeze
  DIE_OPTIONS = DIE_SIDES.map { |sides| [ "d#{sides}", sides ] }.freeze
  UNCHANGED = Object.new.freeze

  belongs_to :party, touch: true
  belongs_to :container, touch: true

  scope :slotted, -> { where(petty: false).where.not(slot_position: nil) }
  scope :petty, -> { where(petty: true) }
  scope :conditions, -> { where.not(condition_kind: nil) }
  scope :wounds, -> { where(condition_kind: "wound") }
  scope :strains, -> { where(condition_kind: "strain") }

  before_validation :apply_item_category_exclusivity, prepend: true
  before_validation :normalize_description
  before_validation :clear_bulky_if_petty

  validates :name, presence: true, length: { maximum: 120 }
  validates :description, length: { maximum: 1000 }, allow_nil: true
  validates :condition_kind, inclusion: { in: CONDITION_KINDS }, allow_nil: true
  validates :condition_value, numericality: { only_integer: true, in: CONDITION_VALUE_RANGE }, if: :condition?
  validates :condition_value, absence: true, unless: :condition?
  validates :die_sides, inclusion: { in: DIE_SIDES }, allow_nil: true
  validate :slot_within_container_capacity
  validate :no_slot_overlap_in_container
  validate :petty_only_in_character_pack
  validate :condition_only_in_character_pack
  validate :condition_cannot_be_petty_or_bulky
  validate :condition_cannot_have_die
  validate :condition_cannot_have_description
  validate :valid_item_category_and_exclusivity
  validate :active_slotted_item_has_position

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

  def display_name
    condition? ? "#{condition_label} (#{condition_value})" : name
  end

  def has_die?
    die_sides.present?
  end

  def die_label
    "d#{die_sides}" if die_sides.present?
  end

  def item_category
    return @item_category if @item_category.present?
    return "armor" if armor_kind.present? || armor_value.present?
    return "weapon" if die_sides.present?
    return "consumable" if uses.present? || uses_max.present?

    "gear"
  end

  def item_category=(value)
    @item_category = value.to_s.strip.downcase.presence
  end

  def category_label
    CATEGORY_LABELS[item_category] || item_category.titleize
  end

  def reload(*)
    @item_category = nil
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

  def update_condition_value!(value)
    unless condition?
      errors.add(:base, "Only Wounds and Strains have a value")
      raise ActiveRecord::RecordInvalid, self
    end

    update!(condition_value: value)
  end

  def update_details!(
    name:,
    bulky: UNCHANGED,
    description: UNCHANGED,
    item_category: UNCHANGED,
    armor_option: UNCHANGED,
    die_sides: UNCHANGED,
    uses: UNCHANGED,
    uses_max: UNCHANGED,
    tag_names: UNCHANGED
  )
    if condition?
      errors.add(:base, "#{condition_label} cannot be renamed or edited")
      raise ActiveRecord::RecordInvalid, self
    end

    new_name = name.to_s.strip
    new_bulky = petty? ? false : (bulky.equal?(UNCHANGED) || bulky.nil? ? self.bulky : ActiveModel::Type::Boolean.new.cast(bulky) == true)

    attributes = { name: new_name, bulky: new_bulky }
    attributes[:description] = description unless description.equal?(UNCHANGED)
    attributes[:item_category] = item_category unless item_category.equal?(UNCHANGED)
    attributes[:armor_option] = armor_option unless armor_option.equal?(UNCHANGED)
    attributes[:die_sides] = die_sides.presence unless die_sides.equal?(UNCHANGED)
    attributes[:uses_max] = uses_max.presence unless uses_max.equal?(UNCHANGED)
    attributes[:uses] = uses.presence unless uses.equal?(UNCHANGED)
    attributes[:tag_names] = tag_names unless tag_names.equal?(UNCHANGED)

    if active? && !petty? && new_bulky && !self.bulky?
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
    def apply_item_category_exclusivity
      case @item_category
      when "gear"
        self.armor_kind = nil
        self.armor_value = nil
        self.die_sides = nil
        self.uses = nil
        self.uses_max = nil
      when "weapon"
        self.armor_kind = nil
        self.armor_value = nil
        self.uses = nil
        self.uses_max = nil
      when "armor"
        self.die_sides = nil
        self.uses = nil
        self.uses_max = nil
      when "consumable"
        self.armor_kind = nil
        self.armor_value = nil
        self.die_sides = nil
      end
    end

    def normalize_description
      self.description = description.to_s.strip.presence
    end

    def clear_bulky_if_petty
      self.bulky = false if petty?
    end

    def slot_within_container_capacity
      return if slot_position.nil? || container.nil?

      if slot_position.negative? || (slot_position + slot_size) > container.capacity
        errors.add(:slot_position, "does not fit within #{container.display_label} (#{container.capacity} slots)")
      end
    end

    def no_slot_overlap_in_container
      return if trashed? || petty? || slot_position.nil? || container.nil?

      occupied = container.occupied_slot_positions(excluding: self)
      if occupied_slots.any? { |pos| occupied.include?(pos) }
        errors.add(:slot_position, "overlaps another item in #{container.display_label}")
      end
    end

    def petty_only_in_character_pack
      return unless petty? && container.present? && !container.supports_petty?

      errors.add(:petty, "items can only be stored in a character pack")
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

    def valid_item_category_and_exclusivity
      if @item_category.present?
        unless CATEGORIES.include?(@item_category)
          errors.add(:item_category, "is not included in the list")
          return
        end

        case @item_category
        when "weapon"
          errors.add(:die_sides, "must be selected for a weapon") if die_sides.blank?
        when "armor"
          errors.add(:armor_option, "must be selected for armor") if armor_kind.blank? && armor_value.blank?
        when "consumable"
          errors.add(:uses_max, "must be set for a consumable") if uses_max.blank?
        end
      end

      active_categories = [
        armor_kind.present? || armor_value.present?,
        die_sides.present?,
        uses.present? || uses_max.present?
      ].count(true)

      if active_categories > 1
        errors.add(:base, "An item can only be one of Weapon, Armor, or Consumable")
      end
    end

    def active_slotted_item_has_position
      return if trashed? || petty?

      if slot_position.nil?
        errors.add(:slot_position, "can't be blank for active slotted items")
      end
    end
end
