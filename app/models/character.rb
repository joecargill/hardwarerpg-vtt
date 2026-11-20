class Character < ApplicationRecord
  include GoldHolder
  include Character::Stats

  belongs_to :party, touch: true
  has_one :pack, as: :owner, class_name: "Container", dependent: :destroy

  validates :name, presence: true

  after_create :create_default_pack!

  delegate :slotted_items, :petty_items, :slots, :occupied_slot_count, :capacity, to: :pack

  def add_fatigue!
    pack.add_fatigue!
  end

  def remove_fatigue!(item_id)
    pack.items.active.where(fatigue: true).find(item_id).destroy!
  end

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
