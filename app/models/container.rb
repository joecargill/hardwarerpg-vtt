class Container < ApplicationRecord
  CHARACTER_PACK_CAPACITY = 10

  PRESETS = {
    "wagon" => { name: "Wagon", capacity: 6 },
    "vault" => { name: "Vault", capacity: 30 },
    "mule" => { name: "Mule", capacity: 4 }
  }.freeze

  Slot = Data.define(:position, :item)

  belongs_to :party, touch: true
  belongs_to :owner, polymorphic: true
  has_many :items, dependent: :destroy

  validates :name, presence: true
  validates :capacity, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 100 }
  validates :kind, presence: true

  def character_pack?
    owner_type == "Character"
  end

  def party_storage?
    owner_type == "Party"
  end

  def supports_petty?
    character_pack?
  end

  def display_label
    character_pack? ? "#{owner.name}'s Pack" : name
  end

  def active_items
    items.active
  end

  def slotted_items
    items.active.slotted.order(:slot_position)
  end

  def petty_items
    items.active.petty.order(:created_at, :id)
  end

  def slots
    indexed = slotted_items.index_by(&:slot_position)
    Array.new(capacity) { |position| Slot.new(position: position, item: indexed[position]) }
  end

  def item_at(position)
    items.active.find_by(slot_position: position)
  end

  def first_available_slot
    occupied = items.active.slotted.pluck(:slot_position).to_set
    (0...capacity).find { |position| !occupied.include?(position) }
  end

  def occupied_slot_count
    items.active.slotted.count
  end

  def full?
    first_available_slot.nil?
  end

  def add_item!(name:, slot_position: nil, petty: false)
    is_petty = ActiveModel::Type::Boolean.new.cast(petty)
    resolved_slot = if is_petty
      nil
    elsif slot_position.present?
      slot_position.to_i
    else
      first_available_slot
    end

    items.create!(
      party: party,
      name: name.to_s.strip,
      slot_position: resolved_slot,
      petty: is_petty
    )
  end
end
