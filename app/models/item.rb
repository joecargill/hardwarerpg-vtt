class Item < ApplicationRecord
  include Item::Movable
  include Item::Trashable

  belongs_to :party, touch: true
  belongs_to :container, touch: true

  scope :slotted, -> { where(petty: false).where.not(slot_position: nil) }
  scope :petty, -> { where(petty: true) }

  validates :name, presence: true, length: { maximum: 120 }
  validate :slot_within_container_capacity
  validate :petty_only_in_character_pack
  validate :active_slotted_item_has_position

  private
    def slot_within_container_capacity
      return if slot_position.nil? || container.nil?

      if slot_position.negative? || slot_position >= container.capacity
        errors.add(:slot_position, "must be between 0 and #{container.capacity - 1}")
      end
    end

    def petty_only_in_character_pack
      return unless petty? && container.present? && !container.supports_petty?

      errors.add(:petty, "items can only be stored in a character pack")
    end

    def active_slotted_item_has_position
      return if trashed? || petty?

      if slot_position.nil?
        errors.add(:slot_position, "can't be blank for active slotted items")
      end
    end
end
