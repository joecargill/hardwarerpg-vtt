class Character < ApplicationRecord
  include GoldHolder

  belongs_to :party, touch: true
  has_one :pack, as: :owner, class_name: "Container", dependent: :destroy

  validates :name, presence: true

  after_create :create_default_pack!

  delegate :slotted_items, :petty_items, :slots, :occupied_slot_count, :capacity, to: :pack

  private
    def create_default_pack!
      create_pack!(
        party: party,
        name: "Pack",
        capacity: Container::CHARACTER_PACK_CAPACITY,
        kind: "pack"
      )
    end
end
