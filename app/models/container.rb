class Container < ApplicationRecord
  CHARACTER_PACK_CAPACITY = 10

  PRESETS = {
    "wagon" => { name: "Wagon", capacity: 6 },
    "vault" => { name: "Vault", capacity: 30 },
    "mule" => { name: "Mule", capacity: 4 }
  }.freeze

  Slot = Data.define(:position, :span, :item)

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
    result = []
    pos = 0

    while pos < capacity
      if (item = indexed[pos])
        span = item.slot_size
        result << Slot.new(position: pos, span: span, item: item)
        pos += span
      else
        result << Slot.new(position: pos, span: 1, item: nil)
        pos += 1
      end
    end

    result
  end

  def occupied_slot_positions(excluding: nil)
    excluded_ids = Array(excluding).compact.map(&:id)
    scope = items.active.slotted
    scope = scope.where.not(id: excluded_ids) if excluded_ids.any?

    scope.each_with_object(Set.new) do |item, set|
      item.occupied_slots.each { |pos| set.add(pos) }
    end
  end

  def occupied_slot_count(excluding: nil)
    occupied_slot_positions(excluding: excluding).size
  end

  def available_slot_count(excluding: nil)
    capacity - occupied_slot_count(excluding: excluding)
  end

  def has_space_for?(size, excluding: nil)
    available_slot_count(excluding: excluding) >= size
  end

  def item_at(position)
    pos = position.to_i
    items.active.slotted.find { |item| item.occupied_slots.include?(pos) }
  end

  def first_available_slot(size: 1, excluding: nil)
    return nil if size > capacity

    occupied = occupied_slot_positions(excluding: excluding)
    (0..(capacity - size)).find do |start_pos|
      (start_pos...(start_pos + size)).none? { |pos| occupied.include?(pos) }
    end
  end

  def full?(size: 1)
    !has_space_for?(size)
  end

  def resolve_bulky_slot!(desired_slot: nil, excluding: nil)
    return nil unless has_space_for?(2, excluding: excluding)

    occupied = occupied_slot_positions(excluding: excluding)

    if desired_slot.present?
      pos = desired_slot.to_i

      # Attempting to place a bulky item in the last slot shifts up to take the slot above
      if pos == capacity - 1
        candidate = capacity - 2
        return candidate if candidate >= 0 && !occupied.include?(candidate) && !occupied.include?(candidate + 1)
      elsif pos >= 0 && pos <= capacity - 2 && !occupied.include?(pos) && !occupied.include?(pos + 1)
        return pos
      elsif pos > 0 && pos < capacity && !occupied.include?(pos - 1) && !occupied.include?(pos)
        return pos - 1
      end
    end

    if (open = first_available_slot(size: 2, excluding: excluding))
      return open
    end

    # Inventory has >= 2 free slots, but they are fragmented; compact to make contiguous room
    compact_slots!(excluding: excluding)
    first_available_slot(size: 2, excluding: excluding)
  end

  def compact_slots!(excluding: nil)
    excluded_ids = Array(excluding).compact.map(&:id)
    scope = items.active.slotted.order(:slot_position)
    scope = scope.where.not(id: excluded_ids) if excluded_ids.any?
    ordered_items = scope.to_a

    transaction do
      Item.where(id: ordered_items.map(&:id)).update_all(slot_position: nil)

      cursor = 0
      ordered_items.each do |item|
        Item.where(id: item.id).update_all(slot_position: cursor)
        cursor += item.slot_size
      end

      party.touch
    end
  end

  def add_item!(name:, slot_position: nil, petty: false, bulky: false)
    is_petty = ActiveModel::Type::Boolean.new.cast(petty) == true
    is_bulky = is_petty ? false : (ActiveModel::Type::Boolean.new.cast(bulky) == true)

    transaction do
      resolved_slot = if is_petty
        nil
      elsif is_bulky
        slot = resolve_bulky_slot!(desired_slot: slot_position)
        if slot.nil?
          invalid_item = items.build(party: party, name: name.to_s.strip, bulky: true)
          invalid_item.errors.add(:base, "Not enough space in #{display_label} for a bulky item (needs 2 slots)")
          raise ActiveRecord::RecordInvalid, invalid_item
        end
        slot
      elsif slot_position.present?
        slot_position.to_i
      else
        first_available_slot
      end

      items.create!(
        party: party,
        name: name.to_s.strip,
        slot_position: resolved_slot,
        petty: is_petty,
        bulky: is_bulky
      )
    end
  end
end
