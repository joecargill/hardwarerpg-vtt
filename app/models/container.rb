class Container < ApplicationRecord
  CHARACTER_PACK_CAPACITY = 10
  CYBERWARE_CAPACITY = 30

  PRESETS = {
    "motorcycle" => { name: "Motorcycle", capacity: 2 },
    "car" => { name: "Car", capacity: 6 },
    "van" => { name: "Van", capacity: 10 },
    "vault" => { name: "Vault", capacity: 30 }
  }.freeze

  TRANSPORT_SUGGESTIONS = [
    { name: "Motorcycle", group_label: "Ground Transport", capacity: 2, kind: "motorcycle" },
    { name: "Car", group_label: "Ground Transport", capacity: 6, kind: "car" },
    { name: "Van", group_label: "Ground Transport", capacity: 10, kind: "van" },
    { name: "Armored Car", group_label: "Ground Transport", capacity: 6, kind: "car" },
    { name: "Armored Van", group_label: "Ground Transport", capacity: 10, kind: "van" },
    { name: "Helicopter", group_label: "Air Transport", capacity: 6, kind: "custom" },
    { name: "Attack Helicopter", group_label: "Air Transport", capacity: 6, kind: "custom" },
    { name: "Fishing Boat", group_label: "Water Transport", capacity: 4, kind: "custom" },
    { name: "Canal Boat", group_label: "Water Transport", capacity: 8, kind: "custom" },
    { name: "Speed Boat", group_label: "Water Transport", capacity: 2, kind: "custom" }
  ].freeze

  def self.suggestion_payloads
    TRANSPORT_SUGGESTIONS.map do |entry|
      {
        name: entry[:name],
        group_label: entry[:group_label],
        traits_summary: "#{entry[:capacity]} slots",
        capacity: entry[:capacity],
        kind: entry[:kind]
      }
    end
  end

  Slot = Data.define(:position, :span, :item)

  belongs_to :party, touch: true
  belongs_to :owner, polymorphic: true
  has_many :items, dependent: :destroy

  before_validation :normalize_name

  validates :name, presence: true, uniqueness: {
    scope: %i[ party_id owner_type owner_id ],
    case_sensitive: false,
    message: "is already used by another container in this party"
  }
  validates :capacity, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 100 }
  validates :kind, presence: true

  def character_pack?
    owner_type == "Character" && kind == "pack"
  end

  def character_cyberware?
    owner_type == "Character" && kind == "cyberware"
  end

  def party_storage?
    owner_type == "Party"
  end

  def supports_petty?
    !character_cyberware?
  end

  def accepts_item?(item)
    character_cyberware? ? item.cyberware? : true
  end

  def cyberware_control_exhausted?(excluding: nil)
    return false unless character_cyberware?

    scope = items.active
    excluded_ids = Array(excluding).compact.map(&:id).compact
    scope = scope.where.not(id: excluded_ids) if excluded_ids.any?
    scope.count >= owner.control_max
  end

  def manageable_by?(other_user)
    return false if other_user.nil?
    return party.member?(other_user) if party_storage?

    owner.manageable_by?(other_user)
  end

  def display_label
    if character_pack?
      "#{owner.name}'s Pack"
    elsif character_cyberware?
      "#{owner.name}'s Installed Cyberware"
    else
      name
    end
  end

  def active_items
    items.active
  end

  def slotted_items
    if items.loaded?
      items.select { |item| item.active? && !item.petty? && item.slot_position.present? }
           .sort_by(&:slot_position)
    else
      items.active.slotted.includes(:item_tags).order(:slot_position)
    end
  end

  def petty_items
    if items.loaded?
      items.select { |item| item.active? && item.petty? }
           .sort_by { |item| [ item.created_at || Time.at(0), item.id || 0 ] }
    else
      items.active.petty.includes(:item_tags).order(:created_at, :id)
    end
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
    if excluding.nil? && items.loaded?
      slotted_items.sum(&:slot_size)
    else
      occupied_slot_positions(excluding: excluding).size
    end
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

  def last_available_slot(size: 1, excluding: nil)
    return nil if size > capacity

    occupied = occupied_slot_positions(excluding: excluding)
    (capacity - size).downto(0).find do |start_pos|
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
    dual_wield: false,
    description: nil,
    item_category: nil,
    armor_option: nil,
    buffer_option: nil,
    cyberware_subtypes: nil,
    die_sides: nil,
    trigger_die_sides: nil,
    trigger_effect: nil,
    uses: nil,
    uses_max: nil,
    tag_names: nil,
    equipped: false
  )
    raw_petty = ActiveModel::Type::Boolean.new.cast(petty) == true
    raw_bulky = ActiveModel::Type::Boolean.new.cast(bulky) == true
    is_petty = raw_petty
    is_bulky = character_cyberware? ? false : raw_bulky

    item_attributes = {
      party: party,
      name: name.to_s.strip,
      petty: is_petty,
      bulky: is_bulky,
      dual_wield: ActiveModel::Type::Boolean.new.cast(dual_wield) == true,
      equipped: ActiveModel::Type::Boolean.new.cast(equipped) == true,
      description: description,
      armor_option: armor_option,
      buffer_option: buffer_option,
      die_sides: die_sides.presence,
      trigger_die_sides: trigger_die_sides.presence,
      trigger_effect: trigger_effect,
      uses: uses.presence,
      uses_max: uses_max.presence
    }
    resolved_category = item_category.presence || (character_cyberware? ? "cyberware" : nil)
    item_attributes[:item_category] = resolved_category if resolved_category.present?
    item_attributes[:cyberware_subtypes] = cyberware_subtypes unless cyberware_subtypes.nil?
    item_attributes[:tag_names] = tag_names unless tag_names.nil?

    if raw_petty && raw_bulky
      invalid_item = items.build(**item_attributes, slot_position: slot_position.presence&.to_i)
      invalid_item.errors.add(:base, "An item cannot be both Bulky and Petty")
      raise ActiveRecord::RecordInvalid, invalid_item
    end

    transaction do
      if character_cyberware? && resolved_category == "cyberware" && cyberware_control_exhausted?
        invalid_item = items.build(**item_attributes)
        invalid_item.errors.add(:base, "Cannot install cyberware when Max CTL is 0")
        raise ActiveRecord::RecordInvalid, invalid_item
      end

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
        slot = first_available_slot
        if slot.nil?
          invalid_item = items.build(**item_attributes)
          message = character_cyberware? ? "Could not install cyberware" : "#{display_label} is full"
          invalid_item.errors.add(:base, message)
          raise ActiveRecord::RecordInvalid, invalid_item
        end
        slot
      end

      items.create!(**item_attributes, slot_position: resolved_slot)
    end
  end

  def add_catalog_item!(key_or_entry, slot_position: nil, petty: nil, uses: nil, equipped: false)
    entry = key_or_entry.is_a?(CatalogItem) ? key_or_entry : CatalogItem.find(key_or_entry)
    raise ArgumentError, "Unknown catalog item: #{key_or_entry}" unless entry

    is_petty = petty.nil? ? entry.petty : petty
    add_item!(
      name: entry.name,
      description: entry.description,
      item_category: entry.item_category,
      cyberware_subtypes: entry.cyberware_subtypes,
      die_sides: entry.die_sides,
      dual_wield: entry.dual_wield,
      trigger_die_sides: entry.trigger_die_sides,
      trigger_effect: entry.trigger_effect,
      armor_option: entry.armor_option,
      buffer_option: entry.buffer_option,
      uses: uses,
      uses_max: entry.uses_max,
      bulky: entry.bulky,
      petty: is_petty,
      slot_position: slot_position,
      tag_names: is_petty ? [] : entry.tag_names,
      equipped: equipped
    )
  end

  def update_details!(name:, capacity:)
    new_capacity = capacity.to_i
    assign_attributes(name: name.to_s.strip, capacity: new_capacity)
    raise ActiveRecord::RecordInvalid, self unless valid?

    occupied = occupied_slot_count
    if new_capacity < occupied
      errors.add(:capacity, "cannot be smaller than the #{occupied} occupied #{'slot'.pluralize(occupied)}")
      raise ActiveRecord::RecordInvalid, self
    end

    transaction do
      slotted = items.active.slotted.order(:slot_position, :id).to_a
      if slotted.any? { |item| item.slot_position + item.slot_size > new_capacity }
        Item.where(id: slotted.map(&:id)).update_all(slot_position: nil)
        cursor = 0
        reordered = slotted.select(&:bulky?) + slotted.reject(&:bulky?)
        reordered.each do |item|
          Item.where(id: item.id).update_all(slot_position: cursor)
          cursor += item.slot_size
        end
      end

      save!
      party.touch
    end
  end

  def destroy_and_trash_items!
    transaction do
      now = Time.current
      label = owner_type == "Character" ? owner.name : display_label
      items.active.update_all(
        container_id: nil,
        slot_position: nil,
        trashed_at: now,
        trashed_from_label: label,
        updated_at: now
      )
      items.trashed.update_all(
        container_id: nil,
        trashed_from_label: label,
        updated_at: now
      )
      items.reload
      destroy!
      party.touch
    end
  end

  def add_condition!(kind, value: 1, source: nil)
    normalized_kind = kind.to_s
    unless Item::Conditionable::CONDITION_KINDS.include?(normalized_kind)
      raise ArgumentError, "Unknown condition kind: #{kind}"
    end

    label = normalized_kind.capitalize
    normalized_source = if normalized_kind == "strain"
      "stress"
    else
      source.presence || "gunshot"
    end

    unless character_pack?
      invalid_item = items.build(
        party: party,
        name: label,
        condition_kind: normalized_kind,
        condition_value: value,
        condition_source: normalized_source
      )
      invalid_item.errors.add(:base, "#{label} can only be added to a character inventory")
      raise ActiveRecord::RecordInvalid, invalid_item
    end

    slot = first_available_slot(size: 1)
    if slot.nil?
      invalid_item = items.build(
        party: party,
        name: label,
        condition_kind: normalized_kind,
        condition_value: value,
        condition_source: normalized_source
      )
      invalid_item.errors.add(:base, "#{display_label} is full")
      raise ActiveRecord::RecordInvalid, invalid_item
    end

    items.create!(
      party: party,
      name: label,
      slot_position: slot,
      condition_kind: normalized_kind,
      condition_value: value,
      condition_source: normalized_source,
      item_category: nil,
      petty: false,
      bulky: false
    )
  end

  def add_fatigue!
    unless character_pack?
      invalid_item = items.build(party: party, name: "Fatigue", fatigue: true)
      invalid_item.errors.add(:base, "Fatigue can only be added to a character inventory")
      raise ActiveRecord::RecordInvalid, invalid_item
    end

    slot = first_available_slot(size: 1)
    if slot.nil?
      invalid_item = items.build(party: party, name: "Fatigue", fatigue: true)
      invalid_item.errors.add(:base, "#{display_label} is full")
      raise ActiveRecord::RecordInvalid, invalid_item
    end

    items.create!(
      party: party,
      name: "Fatigue",
      slot_position: slot,
      fatigue: true,
      item_category: nil,
      petty: false,
      bulky: false
    )
  end

  private
    def normalize_name
      self.name = name.to_s.strip
    end
end
