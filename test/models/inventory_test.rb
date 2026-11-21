require "test_helper"

class InventoryTest < ActiveSupport::TestCase
  setup do
    @party = parties(:iron_lanterns)
    @bram = characters(:bram)
    @lyra = characters(:lyra)
    @wagon = containers(:wagon)
    @vault = containers(:vault)
    @mule = containers(:mule)
  end

  test "character automatically gets a 10-slot pack" do
    torin = @party.characters.create!(name: "Torin")
    assert_not_nil torin.pack
    assert_equal 10, torin.capacity
    assert_equal 10, torin.slots.size
    assert torin.pack.character_pack?
  end

  test "party container presets have expected capacities" do
    assert_equal 6, @wagon.capacity
    assert_equal 30, @vault.capacity
    assert_equal 4, @mule.capacity
    assert @wagon.party_storage?
  end

  test "adding slotted and petty items" do
    sword = @bram.pack.add_item!(name: "Sword", slot_position: 0)
    coin = @bram.pack.add_item!(name: "Lucky Coin", petty: true)

    assert_equal 0, sword.slot_position
    assert_not sword.petty?
    assert_nil coin.slot_position
    assert coin.petty?
    assert_equal 1, @bram.occupied_slot_count
    assert_equal [ coin ], @bram.petty_items.to_a
  end

  test "petty items cannot be added to party storage containers" do
    assert_raises(ActiveRecord::RecordInvalid) do
      @wagon.add_item!(name: "Chalk", petty: true)
    end
  end

  test "moving item within a container and between containers" do
    torch = @bram.pack.add_item!(name: "Torch", slot_position: 0)

    torch.move_to!(target_container: @bram.pack, slot_position: 4)
    assert_equal 4, torch.reload.slot_position

    torch.move_to!(target_container: @wagon, slot_position: 2)
    assert_equal @wagon, torch.reload.container
    assert_equal 2, torch.slot_position

    torch.move_to!(target_container: @lyra.pack, slot_position: 1)
    assert_equal @lyra.pack, torch.reload.container
    assert_equal 1, torch.slot_position
  end

  test "moving item onto an occupied slot swaps the two items atomically" do
    sword = @bram.pack.add_item!(name: "Sword", slot_position: 0)
    bow = @lyra.pack.add_item!(name: "Bow", slot_position: 3)

    sword.move_to!(target_container: @lyra.pack, slot_position: 3)

    assert_equal @lyra.pack, sword.reload.container
    assert_equal 3, sword.slot_position

    assert_equal @bram.pack, bow.reload.container
    assert_equal 0, bow.slot_position
  end

  test "moving slotted item to character petty zone clears slot_position" do
    chalk = @bram.pack.add_item!(name: "Chalk", slot_position: 2)

    chalk.move_to!(target_container: @lyra.pack, petty: true)

    assert_equal @lyra.pack, chalk.reload.container
    assert chalk.petty?
    assert_nil chalk.slot_position
    assert_equal 0, @bram.occupied_slot_count
  end

  test "trashing and restoring items" do
    lantern = @bram.pack.add_item!(name: "Lantern", slot_position: 1)
    lantern.trash!

    assert lantern.reload.trashed?
    assert_nil lantern.slot_position
    assert_equal 0, @bram.occupied_slot_count
    assert_includes @party.trashed_items, lantern

    lantern.restore!
    assert lantern.reload.active?
    assert_equal @bram.pack, lantern.container
    assert_equal 0, lantern.slot_position
  end

  test "restoring item falls back to another party container when original container is full" do
    rope = @mule.add_item!(name: "Rope", slot_position: 0)
    rope.trash!

    # Fill all 4 slots of the mule
    4.times { |i| @mule.add_item!(name: "Crate #{i}", slot_position: i) }
    assert @mule.full?

    rope.restore!
    assert rope.reload.active?
    assert_not_equal @mule, rope.container
    assert_not_nil rope.slot_position
  end

  test "dragging trashed item directly onto an empty slot restores it there" do
    vial = items(:trashed_vial)
    assert vial.trashed?

    vial.move_to!(target_container: @vault, slot_position: 15)
    assert vial.reload.active?
    assert_equal @vault, vial.container
    assert_equal 15, vial.slot_position
  end

  test "gold tracking clamps at zero and does not consume slots" do
    @bram.adjust_gold!(-50)
    assert_equal 0, @bram.reload.gold

    @party.set_gold!(500)
    assert_equal 500, @party.reload.gold
    assert_equal 0, @bram.occupied_slot_count
  end

  test "bulky items occupy 2 slots in data and render with span 2" do
    armor = @bram.pack.add_item!(name: "Plate Armor", slot_position: 2, bulky: true)

    assert armor.bulky?
    assert_equal 2, armor.slot_size
    assert_equal [ 2, 3 ], armor.occupied_slots
    assert_equal 2, @bram.occupied_slot_count
    assert_equal 9, @bram.slots.size

    bulky_slot = @bram.slots.find { |s| s.item == armor }
    assert_equal 2, bulky_slot.position
    assert_equal 2, bulky_slot.span
  end

  test "adding a bulky item to the last slot shifts up to take the slot above" do
    halberd = @bram.pack.add_item!(name: "Halberd", slot_position: 9, bulky: true)

    assert_equal 8, halberd.slot_position
    assert_equal [ 8, 9 ], halberd.occupied_slots
  end

  test "adding a bulky item to a fragmented container places it at the target slot with minimal item movement" do
    # 6-slot wagon with items at 0, 2, 4 -> 3 free slots (1, 3, 5), none adjacent
    a = @wagon.add_item!(name: "Crate A", slot_position: 0)
    b = @wagon.add_item!(name: "Crate B", slot_position: 2)
    c = @wagon.add_item!(name: "Crate C", slot_position: 4)

    barrel = @wagon.add_item!(name: "Heavy Barrel", slot_position: 1, bulky: true)

    assert_equal 0, a.reload.slot_position
    assert_equal [ 1, 2 ], barrel.reload.occupied_slots
    assert_equal 3, b.reload.slot_position
    assert_equal 4, c.reload.slot_position
    assert_equal 5, @wagon.occupied_slot_count
  end

  test "dragging a bulky item to the last slot shifts only nearby items and leaves distant items untouched" do
    a = @bram.pack.add_item!(name: "Torch", slot_position: 0)
    b = @bram.pack.add_item!(name: "Rope", slot_position: 7)
    c = @bram.pack.add_item!(name: "Rations", slot_position: 8)
    halberd = @wagon.add_item!(name: "Halberd", slot_position: 0, bulky: true)

    # Drop Halberd on empty slot 9 (last slot) -> ideal start is 8..9
    halberd.move_to!(target_container: @bram.pack, slot_position: 9)

    assert_equal 0, a.reload.slot_position
    assert_equal 6, b.reload.slot_position
    assert_equal 7, c.reload.slot_position
    assert_equal [ 8, 9 ], halberd.reload.occupied_slots
  end

  test "bulky item lands as close as possible when exact target slot cannot fit another bulky item" do
    # 4-slot mule with bulky Crate at 0..1; empty slots 2..3
    crate = @mule.add_item!(name: "Heavy Crate", slot_position: 0, bulky: true)
    barrel = @wagon.add_item!(name: "Heavy Barrel", slot_position: 0, bulky: true)

    # Dropping on slot 2 fits directly at 2..3 without moving Crate
    barrel.move_to!(target_container: @mule, slot_position: 2)
    assert_equal [ 0, 1 ], crate.reload.occupied_slots
    assert_equal [ 2, 3 ], barrel.reload.occupied_slots
  end

  test "editing an item updates name and bulky status with auto-reorganization" do
    a = @mule.add_item!(name: "Rope", slot_position: 0)
    b = @mule.add_item!(name: "Lantern", slot_position: 2)

    # Mule has 4 slots: 0 (Rope), 1 (empty), 2 (Lantern), 3 (empty)
    # Making Lantern bulky at slot 2 takes slots 2..3
    b.update_details!(name: "Heavy Lantern", bulky: true)
    assert_equal "Heavy Lantern", b.reload.name
    assert b.bulky?
    assert_equal [ 2, 3 ], b.occupied_slots
    assert_equal 3, @mule.occupied_slot_count

    # Making Rope bulky now fails because only 1 free slot remains (needs 2 total, only 1 extra)
    # Wait: Rope already holds 1 slot, and slot 1 is free -> total 2 slots available for Rope!
    a.update_details!(name: "Huge Rope", bulky: true)
    assert a.reload.bulky?
    assert_equal [ 0, 1 ], a.occupied_slots
    assert_equal 4, @mule.occupied_slot_count

    # Unchecking bulky frees the second slot
    a.update_details!(name: "Normal Rope", bulky: false)
    assert_not a.reload.bulky?
    assert_equal 3, @mule.occupied_slot_count
  end

  test "swapping a 1-slot item with a bulky item succeeds when space allows and fails when full" do
    greatsword = @bram.pack.add_item!(name: "Greatsword", slot_position: 0, bulky: true)
    dagger = @mule.add_item!(name: "Dagger", slot_position: 0)

    # Mule has 4 slots (1 occupied by Dagger, 3 free) -> can hold Greatsword
    greatsword.move_to!(target_container: @mule, slot_position: 0)
    assert_equal @mule, greatsword.reload.container
    assert_equal @bram.pack, dagger.reload.container

    # Fill remaining 2 slots of Mule (Greatsword takes 2, + 2 items = 4/4 full)
    @mule.add_item!(name: "Sack 1", slot_position: 2)
    @mule.add_item!(name: "Sack 2", slot_position: 3)
    assert_equal 4, @mule.occupied_slot_count

    # Now fill Bram's pack completely (10/10)
    9.times { |i| @bram.pack.add_item!(name: "Gear #{i}", slot_position: i + 1) }
    assert_equal 10, @bram.occupied_slot_count

    # Swapping Greatsword (2 slots) into full Bram's pack (only 1 slot freed by Dagger) must fail
    assert_raises(ActiveRecord::RecordInvalid) do
      greatsword.move_to!(target_container: @bram.pack, slot_position: 0)
    end
  end

  test "rolling stats produces 3d6 attributes and 1d6 hp" do
    stats = Character.roll_stats

    %i[strength dexterity willpower].each do |attr|
      assert_includes 3..18, stats[attr]
      assert_equal stats[attr], stats[:"#{attr}_max"]
    end

    assert_includes 1..6, stats[:hp]
    assert_equal stats[:hp], stats[:hp_max]
  end

  test "adjusting character attributes and hp clamps between 0 and max" do
    @bram.adjust_stat!(:strength, -20)
    assert_equal 0, @bram.reload.strength

    @bram.adjust_stat!(:strength, 99)
    assert_equal @bram.strength_max, @bram.reload.strength

    @bram.adjust_stat!(:hp, -2)
    assert_equal 3, @bram.reload.hp
  end

  test "full 10-slot inventory overrides effective_hp to 0 and restores previous hp when freed" do
    @bram.adjust_stat!(:hp, -1)
    assert_equal 4, @bram.reload.effective_hp

    8.times { |i| @bram.pack.add_item!(name: "Gear #{i}", slot_position: i) }
    @bram.add_condition!(:wound)
    assert_not @bram.inventory_full?
    assert_equal 4, @bram.effective_hp

    strain = @bram.add_condition!(:strain)
    assert @bram.inventory_full?
    assert_equal 0, @bram.effective_hp
    assert_equal 4, @bram.hp

    @bram.remove_condition!(strain.id)
    assert_not @bram.inventory_full?
    assert_equal 4, @bram.effective_hp
  end

  test "wound and strain default to 1, validate range 1..12, and format display_name" do
    wound = @bram.add_condition!(:wound)
    strain = @bram.add_condition!(:strain)

    assert wound.condition?
    assert wound.wound?
    assert_not wound.strain?
    assert_equal 1, wound.condition_value
    assert_equal "Wound (1)", wound.display_name

    assert strain.condition?
    assert strain.strain?
    assert_not strain.wound?
    assert_equal 1, strain.condition_value
    assert_equal "Strain (1)", strain.display_name

    @bram.update_condition!(strain.id, value: 9)
    assert_equal 9, strain.reload.condition_value
    assert_equal "Strain (9)", strain.display_name

    @bram.update_condition!(wound.id, value: 12)
    assert_equal 12, wound.reload.condition_value
    assert_equal "Wound (12)", wound.display_name

    [ 0, 13, -1, 2.5, "abc" ].each do |bad_value|
      assert_raises(ActiveRecord::RecordInvalid) do
        @bram.update_condition!(strain.id, value: bad_value)
      end
    end
  end

  test "wound and strain cannot be renamed, added to party containers, or moved out of character inventory" do
    wound = @bram.add_condition!(:wound)
    strain = @bram.add_condition!(:strain)

    assert_raises(ActiveRecord::RecordInvalid) do
      wound.update_details!(name: "Renamed", bulky: false)
    end

    assert_raises(ActiveRecord::RecordInvalid) do
      @wagon.add_condition!(:wound)
    end

    assert_raises(ActiveRecord::RecordInvalid) do
      @wagon.add_condition!(:strain)
    end

    assert_raises(ActiveRecord::RecordInvalid) do
      strain.move_to!(target_container: @wagon, slot_position: 0)
    end

    assert_raises(ActiveRecord::RecordInvalid) do
      strain.move_to!(target_container: @bram.pack, petty: true)
    end

    assert_raises(ActiveRecord::RecordInvalid) do
      wound.move_to!(target_container: @lyra.pack, slot_position: 0)
    end

    # Wound and Strain can still be reordered within the character's own pack
    strain.move_to!(target_container: @bram.pack, slot_position: 5)
    assert_equal 5, strain.reload.slot_position

    # Trashing a condition removes it directly instead of moving to trash
    wound.trash!
    assert_not Item.exists?(wound.id)
  end

  test "character armor calculation applies Cairn stacking rules and cap at 3" do
    assert_equal 0, @bram.armor

    # 1. Item 1 (2 Armor) = 2 Armor
    chainmail = @bram.pack.add_item!(name: "Chainmail", slot_position: 0, bulky: true, armor_option: "2")
    assert_equal "base", chainmail.armor_kind
    assert_equal 2, chainmail.armor_value
    assert_equal "2", chainmail.armor_short_label
    assert_equal "2 Armor", chainmail.armor_label
    assert_equal 2, @bram.armor

    # 2. Item 1 (2 Armor) & Item 2 (+1 Armor) = 3 Armor
    shield = @bram.pack.add_item!(name: "Shield", slot_position: 2, armor_option: "+1")
    assert shield.bonus_armor?
    assert_equal "+1 Armor", shield.armor_label
    assert_equal 3, @bram.armor

    # Extra bonus armor still caps at 3
    helm = @bram.pack.add_item!(name: "Helm", slot_position: 3, armor_option: "+1")
    assert_equal 3, @bram.armor
    helm.destroy!

    # 3. Item 1 (2 Armor) & Item 3 (1 Armor) = 2 Armor (highest base wins)
    shield.destroy!
    gambeson = @bram.pack.add_item!(name: "Gambeson", slot_position: 2, armor_option: "1")
    assert_equal 2, @bram.armor
    gambeson.destroy!

    # 4. Item 2 (+1 Armor) & Item 4 (+2 Armor) = 3 Armor
    chainmail.destroy!
    @bram.pack.add_item!(name: "Shield", slot_position: 0, armor_option: "+1")
    tower_shield = @bram.pack.add_item!(name: "Ward Ring", petty: true, armor_option: "+2")
    assert_equal 3, @bram.armor

    # Moving to party storage or trashing stops counting toward character armor
    tower_shield.trash!
    assert_equal 1, @bram.armor

    @bram.pack.item_at(0).move_to!(target_container: @wagon, slot_position: 0)
    assert_equal 0, @bram.armor

    [ "0", "4", "+4", "heavy" ].each do |bad_armor|
      assert_raises(ActiveRecord::RecordInvalid) do
        @bram.pack.add_item!(name: "Bad Armor", slot_position: 5, armor_option: bad_armor)
      end
    end
  end

  test "die options validate d4 through d12" do
    [ 4, 6, 8, 10, 12 ].each_with_index do |sides, idx|
      weapon = @bram.pack.add_item!(name: "Weapon #{sides}", slot_position: idx, die_sides: sides)
      assert weapon.has_die?
      assert_equal "d#{sides}", weapon.die_label
    end

    [ 2, 3, 20 ].each do |bad_sides|
      assert_raises(ActiveRecord::RecordInvalid) do
        @bram.pack.add_item!(name: "Bad Weapon", slot_position: 9, die_sides: bad_sides)
      end
    end
  end

  test "fixed item tags are validated, preserved on partial edits, and stripped when moved to petty" do
    rifle = @bram.pack.add_item!(
      name: "Pulse Rifle",
      slot_position: 0,
      die_sides: 8,
      tag_names: [ "Autofire", " precise ", "autofire" ]
    )
    assert_equal %w[ autofire precise ], rifle.reload.tag_names

    # Partial update_details! omitting tag_names keeps existing tags
    rifle.update_details!(name: "Heavy Pulse Rifle", bulky: true)
    assert_equal %w[ autofire precise ], rifle.reload.tag_names

    # Explicit empty tag_names clears tags
    rifle.update_details!(name: "Heavy Pulse Rifle", tag_names: [])
    assert_equal [], rifle.reload.tag_names

    # Re-assign tags and test moving to petty strips them cleanly
    rifle.update_details!(name: "Carbine", bulky: false, tag_names: %w[ slow blast ])
    assert_equal %w[ slow blast ], rifle.reload.tag_names

    rifle.move_to!(target_container: @bram.pack, petty: true)
    assert rifle.reload.petty?
    assert_equal [], rifle.tag_names

    # Swapping a tagged slotted item into a petty slot also strips tags cleanly
    grenade = @bram.pack.add_item!(name: "Grenade", slot_position: 2, tag_names: [ "blast" ])
    rifle.move_to!(target_container: @bram.pack, slot_position: 2)
    assert grenade.reload.petty?
    assert_equal [], grenade.tag_names

    # Unknown tags and tags on petty items are rejected
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Custom", slot_position: 5, tag_names: [ "cursed" ])
    end

    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Ring", petty: true, tag_names: [ "precise" ])
    end
  end

  test "usage tracking defaults to max, clamps 0..max, and stays in slot at zero" do
    torch = @bram.pack.add_item!(name: "Torch", slot_position: 0, uses_max: 3)
    assert torch.has_uses?
    assert_equal 3, torch.uses
    assert_equal "3/3", torch.uses_label
    assert_not torch.depleted?

    torch.adjust_uses!(-1)
    assert_equal 2, torch.reload.uses

    torch.adjust_uses!(-5)
    assert_equal 0, torch.reload.uses
    assert torch.depleted?
    assert torch.active?
    assert_equal 0, torch.slot_position

    torch.adjust_uses!(10)
    assert_equal 3, torch.reload.uses

    plain = @bram.pack.add_item!(name: "Crowbar", slot_position: 1)
    assert_raises(ActiveRecord::RecordInvalid) { plain.adjust_uses!(-1) }

    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Overfilled", slot_position: 2, uses: 4, uses_max: 3)
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "NoMax", slot_position: 2, uses: 2)
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "ZeroMax", slot_position: 2, uses_max: 0)
    end
  end

  test "conditions cannot have armor, die, uses, description, or tags" do
    wound = @bram.add_condition!(:wound)

    assert_raises(ActiveRecord::RecordInvalid) { wound.update!(armor_option: "1") }
    assert_raises(ActiveRecord::RecordInvalid) { wound.update!(die_sides: 6) }
    assert_raises(ActiveRecord::RecordInvalid) { wound.update!(uses_max: 3) }
    assert_raises(ActiveRecord::RecordInvalid) { wound.update!(description: "Ouch") }
    assert_raises(ActiveRecord::RecordInvalid) { wound.update!(tag_names: [ "slow" ]) }
  end

  test "item categories are mutually exclusive, switch cleanly, and validate required category fields" do
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Hybrid 1", slot_position: 0, armor_option: "1", die_sides: 6)
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Hybrid 2", slot_position: 0, die_sides: 6, uses_max: 2)
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Hybrid 3", slot_position: 0, armor_option: "+1", uses_max: 2)
    end

    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Missing Die", slot_position: 0, item_category: "weapon")
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Missing Armor", slot_position: 0, item_category: "armor")
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Missing Uses", slot_position: 0, item_category: "consumable")
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Unknown Cat", slot_position: 0, item_category: "artifact")
    end

    item = @bram.pack.add_item!(
      name: "Plate",
      slot_position: 0,
      item_category: "armor",
      armor_option: "2",
      description: "  Heavy plate armor  "
    )
    assert_equal "armor", item.item_category
    assert_equal "Armor", item.category_label
    assert_equal "Heavy plate armor", item.description
    assert_equal 2, @bram.armor

    # Switch Armor -> Weapon (clears armor fields)
    item.update_details!(name: "Halberd", item_category: "weapon", die_sides: 10, tag_names: [ "slow" ])
    assert_equal "weapon", item.reload.item_category
    assert_nil item.armor_kind
    assert_nil item.armor_value
    assert_equal 10, item.die_sides
    assert_equal 0, @bram.armor

    # Switch Weapon -> Consumable (clears die_sides)
    item.update_details!(name: "Rations", item_category: "consumable", uses_max: 3)
    assert_equal "consumable", item.reload.item_category
    assert_nil item.die_sides
    assert_equal 3, item.uses
    assert_equal 3, item.uses_max

    # Switch Consumable -> Gear (clears uses and blank description normalizes to nil)
    item.update_details!(name: "Crowbar", item_category: "gear", description: "   ")
    assert_equal "gear", item.reload.item_category
    assert_nil item.uses
    assert_nil item.uses_max
    assert_nil item.description

    assert_raises(ActiveRecord::RecordInvalid) do
      item.update_details!(name: "Too Long", description: "a" * 1001)
    end
  end
end
