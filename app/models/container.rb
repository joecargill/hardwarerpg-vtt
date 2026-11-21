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
    items.active.slotted.includes(:item_tags).order(:slot_position)
  end

  def petty_items
    items.active.petty.includes(:item_tags).order(:created_at, :id)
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
    plan = BulkySlotPlanner.new(self, desired_slot: desired_slot, excluding: excluding).call
    return nil if plan.nil?

    if plan.reassignments.any?
      transaction do
        Item.where(id: plan.reassignments.keys.map(&:id)).update_all(slot_position: nil)
        plan.reassignments.each do |item, new_slot|
          Item.where(id: item.id).update_all(slot_position: new_slot)
        end
        party.touch
      end
    end

    plan.bulky_slot
  end

  def add_item!(
    name:,
    slot_position: nil,
    petty: false,
    bulky: false,
    description: nil,
    item_category: nil,
    armor_option: nil,
    die_sides: nil,
    uses: nil,
    uses_max: nil,
    tag_names: nil
  )
    is_petty = ActiveModel::Type::Boolean.new.cast(petty) == true
    is_bulky = is_petty ? false : (ActiveModel::Type::Boolean.new.cast(bulky) == true)

    item_attributes = {
      party: party,
      name: name.to_s.strip,
      petty: is_petty,
      bulky: is_bulky,
      description: description,
      armor_option: armor_option,
      die_sides: die_sides.presence,
      uses: uses.presence,
      uses_max: uses_max.presence
    }
    item_attributes[:item_category] = item_category if item_category.present?
    item_attributes[:tag_names] = tag_names unless tag_names.nil?

    transaction do
      resolved_slot = if is_petty
        nil
      elsif is_bulky
        slot = resolve_bulky_slot!(desired_slot: slot_position)
        if slot.nil?
          invalid_item = items.build(**item_attributes, slot_position: slot_position.presence&.to_i)
          invalid_item.errors.add(:base, "Not enough space in #{display_label} for a bulky item (needs 2 slots)")
          raise ActiveRecord::RecordInvalid, invalid_item
        end
        slot
      elsif slot_position.present?
        slot_position.to_i
      else
        first_available_slot
      end

      items.create!(**item_attributes, slot_position: resolved_slot)
    end
  end

  def add_condition!(kind, value: 1)
    normalized_kind = kind.to_s
    unless Item::CONDITION_KINDS.include?(normalized_kind)
      raise ArgumentError, "Unknown condition kind: #{kind}"
    end

    label = normalized_kind.capitalize

    unless character_pack?
      invalid_item = items.build(party: party, name: label, condition_kind: normalized_kind, condition_value: value)
      invalid_item.errors.add(:base, "#{label} can only be added to a character inventory")
      raise ActiveRecord::RecordInvalid, invalid_item
    end

    slot = first_available_slot(size: 1)
    if slot.nil?
      invalid_item = items.build(party: party, name: label, condition_kind: normalized_kind, condition_value: value)
      invalid_item.errors.add(:base, "#{display_label} is full")
      raise ActiveRecord::RecordInvalid, invalid_item
    end

    items.create!(
      party: party,
      name: label,
      slot_position: slot,
      condition_kind: normalized_kind,
      condition_value: value,
      petty: false,
      bulky: false
    )
  end
end
