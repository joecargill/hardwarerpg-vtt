class Item < ApplicationRecord
  include Item::Movable
  include Item::Trashable

  CONDITION_KINDS = %w[ wound strain ].freeze
  CONDITION_VALUE_RANGE = (1..12).freeze

  belongs_to :party, touch: true
  belongs_to :container, touch: true

  scope :slotted, -> { where(petty: false).where.not(slot_position: nil) }
  scope :petty, -> { where(petty: true) }
  scope :conditions, -> { where.not(condition_kind: nil) }
  scope :wounds, -> { where(condition_kind: "wound") }
  scope :strains, -> { where(condition_kind: "strain") }

  before_validation :clear_bulky_if_petty

  validates :name, presence: true, length: { maximum: 120 }
  validates :condition_kind, inclusion: { in: CONDITION_KINDS }, allow_nil: true
  validates :condition_value, numericality: { only_integer: true, in: CONDITION_VALUE_RANGE }, if: :condition?
  validates :condition_value, absence: true, unless: :condition?
  validate :slot_within_container_capacity
  validate :no_slot_overlap_in_container
  validate :petty_only_in_character_pack
  validate :condition_only_in_character_pack
  validate :condition_cannot_be_petty_or_bulky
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

  def update_details!(name:, bulky: nil)
    if condition?
      errors.add(:base, "#{condition_label} cannot be renamed or made bulky")
      raise ActiveRecord::RecordInvalid, self
    end

    new_name = name.to_s.strip
    new_bulky = petty? ? false : (bulky.nil? ? self.bulky : ActiveModel::Type::Boolean.new.cast(bulky) == true)

    if active? && !petty? && new_bulky && !self.bulky?
      unless container.has_space_for?(2, excluding: self)
        errors.add(:base, "Not enough space in #{container.display_label} to make this item bulky (needs 2 slots)")
        raise ActiveRecord::RecordInvalid, self
      end

      transaction do
        current_pos = slot_position
        update_columns(slot_position: nil)
        resolved_slot = container.resolve_bulky_slot!(desired_slot: current_pos, excluding: self)
        update!(name: new_name, bulky: true, slot_position: resolved_slot)
      end
    else
      update!(name: new_name, bulky: new_bulky)
    end
  end

  private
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

    def active_slotted_item_has_position
      return if trashed? || petty?

      if slot_position.nil?
        errors.add(:slot_position, "can't be blank for active slotted items")
      end
    end
end
