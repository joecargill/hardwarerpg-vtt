require "test_helper"

class InventoryTest < ActiveSupport::TestCase
  setup do
    @party = parties(:iron_lanterns)
    @bram = characters(:bram)
    @lyra = characters(:lyra)
    @car = containers(:car)
    @vault = containers(:vault)
    @motorcycle = containers(:motorcycle)
  end

  test "character automatically gets a 10-slot pack and an installed cyberware container" do
    torin = @party.characters.create!(Character.roll_profile.merge(name: "Torin"))
    assert_not_nil torin.pack
    assert_not_nil torin.installed_cyberware
    assert_equal 10, torin.capacity
    assert_equal 10, torin.slots.size
    assert torin.pack.character_pack?
    assert torin.installed_cyberware.character_cyberware?
    assert_equal 30, torin.installed_cyberware.capacity
    assert_equal "Installed Cyberware", torin.installed_cyberware.name
  end

  test "party container presets have expected capacities" do
    assert_equal 2, @motorcycle.capacity
    assert_equal 6, @car.capacity
    assert_equal 30, @vault.capacity
    van = @party.create_container_from_preset!("van")
    assert_equal 10, van.capacity
    assert @car.party_storage?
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

  test "petty items are supported in party storage containers but rejected in installed cyberware" do
    chalk = @car.add_item!(name: "Chalk", petty: true)
    assert chalk.petty?
    assert_nil chalk.slot_position
    assert_includes @car.petty_items, chalk

    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.installed_cyberware.add_item!(name: "Chip", item_category: "cyberware", petty: true)
    end
  end

  test "petty tag is mutually exclusive with bulky, restricted to gear/consumable, and moves between petty and slot" do
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Heavy Coin", petty: true, bulky: true)
    end

    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Tiny Pistol", petty: true, item_category: "weapon", die_sides: 4)
    end

    # Adding in a slot with petty: true places it in Petty instead of the slot
    lighter = @bram.pack.add_item!(name: "Lighter", slot_position: 3, petty: true)
    assert lighter.petty?
    assert_nil lighter.slot_position

    # Removing petty tag moves it to an inventory slot
    lighter.update_details!(name: "Lighter", petty: false)
    assert_not lighter.reload.petty?
    assert_equal 0, lighter.slot_position

    # Adding petty tag moves a gear/consumable item back to Petty and strips tags
    lighter.update_details!(name: "Lighter", tag_names: %w[ slow ])
    lighter.update_details!(name: "Lighter", petty: true)
    assert lighter.reload.petty?
    assert_nil lighter.slot_position
    assert_equal [], lighter.tag_names

    # Removing petty tag when inventory is full fails validation
    10.times { |i| @bram.pack.add_item!(name: "Filler #{i}", slot_position: i) }
    assert_raises(ActiveRecord::RecordInvalid) do
      lighter.update_details!(name: "Lighter", petty: false)
    end
    assert lighter.reload.petty?
  end

  test "moving a petty item to another container preserves petty status" do
    coin = @bram.pack.add_item!(name: "Lucky Coin", petty: true)
    coin.move_to!(target_container: @car)
    assert_equal @car, coin.reload.container
    assert coin.petty?
    assert_nil coin.slot_position
  end

  test "moving item within a container and between containers" do
    torch = @bram.pack.add_item!(name: "Torch", slot_position: 0)

    torch.move_to!(target_container: @bram.pack, slot_position: 4)
    assert_equal 4, torch.reload.slot_position

    torch.move_to!(target_container: @car, slot_position: 2)
    assert_equal @car, torch.reload.container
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

  test "moving slotted item to petty via move_to! is disallowed and moving petty item into slot via move_to! is disallowed" do
    chalk = @bram.pack.add_item!(name: "Chalk", slot_position: 2, item_category: "gear")
    blade = @bram.pack.add_item!(name: "Blade", slot_position: 3, item_category: "weapon", die_sides: 6)
    coin = @bram.pack.add_item!(name: "Coin", petty: true, item_category: "gear")

    assert_raises(ActiveRecord::RecordInvalid) do
      chalk.move_to!(target_container: @lyra.pack, petty: true)
    end
    assert_equal @bram.pack, chalk.reload.container
    assert_equal 2, chalk.slot_position
    assert_not chalk.petty?

    assert_raises(ActiveRecord::RecordInvalid) do
      blade.move_to!(target_container: @bram.pack, petty: true)
    end
    assert_equal 3, blade.reload.slot_position
    assert_not blade.petty?

    assert_raises(ActiveRecord::RecordInvalid) do
      coin.move_to!(target_container: @lyra.pack, slot_position: 1)
    end
    assert_equal @bram.pack, coin.reload.container
    assert coin.petty?
    assert_nil coin.slot_position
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

  test "restoring item falls back to another party container when original container is full and skips cyberware" do
    rope = @motorcycle.add_item!(name: "Rope", slot_position: 0)
    rope.trash!

    2.times { |i| @motorcycle.add_item!(name: "Crate #{i}", slot_position: i) }
    assert @motorcycle.full?

    rope.restore!
    assert rope.reload.active?
    assert_not_equal @motorcycle, rope.container
    assert_not rope.container.character_cyberware?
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
    @party.set_gold!("1,000,000")
    assert_equal 1_000_000, @party.reload.gold
    assert_equal 0, @bram.occupied_slot_count
  end

  test "bulky items occupy 2 slots in data and render with span 2" do
    armor = @bram.pack.add_item!(
      name: "Plate Armor",
      slot_position: 2,
      bulky: true,
      item_category: "protection",
      armor_option: "2"
    )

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
    a = @car.add_item!(name: "Crate A", slot_position: 0)
    b = @car.add_item!(name: "Crate B", slot_position: 2)
    c = @car.add_item!(name: "Crate C", slot_position: 4)

    barrel = @car.add_item!(name: "Heavy Barrel", slot_position: 1, bulky: true)

    assert_equal 0, a.reload.slot_position
    assert_equal [ 1, 2 ], barrel.reload.occupied_slots
    assert_equal 3, b.reload.slot_position
    assert_equal 4, c.reload.slot_position
    assert_equal 5, @car.occupied_slot_count
  end

  test "dragging a bulky item to the last slot shifts only nearby items and leaves distant items untouched" do
    a = @bram.pack.add_item!(name: "Torch", slot_position: 0)
    b = @bram.pack.add_item!(name: "Rope", slot_position: 7)
    c = @bram.pack.add_item!(name: "Rations", slot_position: 8)
    halberd = @car.add_item!(name: "Halberd", slot_position: 0, bulky: true)

    halberd.move_to!(target_container: @bram.pack, slot_position: 9)

    assert_equal 0, a.reload.slot_position
    assert_equal 6, b.reload.slot_position
    assert_equal 7, c.reload.slot_position
    assert_equal [ 8, 9 ], halberd.reload.occupied_slots
  end

  test "bulky item lands as close as possible when exact target slot cannot fit another bulky item" do
    crate = @car.add_item!(name: "Heavy Crate", slot_position: 0, bulky: true)
    barrel = @vault.add_item!(name: "Heavy Barrel", slot_position: 0, bulky: true)

    barrel.move_to!(target_container: @car, slot_position: 2)
    assert_equal [ 0, 1 ], crate.reload.occupied_slots
    assert_equal [ 2, 3 ], barrel.reload.occupied_slots
  end

  test "editing an item updates name and bulky status with auto-reorganization" do
    cargo = @party.containers.create!(party: @party, name: "Crate", capacity: 4, kind: "custom", position: 9)
    a = cargo.add_item!(name: "Rope", slot_position: 0)
    b = cargo.add_item!(name: "Lantern", slot_position: 2)

    b.update_details!(name: "Heavy Lantern", bulky: true)
    assert_equal "Heavy Lantern", b.reload.name
    assert b.bulky?
    assert_equal [ 2, 3 ], b.occupied_slots
    assert_equal 3, cargo.occupied_slot_count

    a.update_details!(name: "Huge Rope", bulky: true)
    assert a.reload.bulky?
    assert_equal [ 0, 1 ], a.occupied_slots
    assert_equal 4, cargo.occupied_slot_count

    a.update_details!(name: "Normal Rope", bulky: false)
    assert_not a.reload.bulky?
    assert_equal 3, cargo.occupied_slot_count
  end

  test "swapping a 1-slot item with a bulky item succeeds when space allows and fails when full" do
    cargo = @party.containers.create!(party: @party, name: "Crate", capacity: 4, kind: "custom", position: 9)
    greatsword = @bram.pack.add_item!(name: "Greatsword", slot_position: 0, bulky: true)
    dagger = cargo.add_item!(name: "Dagger", slot_position: 0)

    greatsword.move_to!(target_container: cargo, slot_position: 0)
    assert_equal cargo, greatsword.reload.container
    assert_equal @bram.pack, dagger.reload.container

    cargo.add_item!(name: "Sack 1", slot_position: 2)
    cargo.add_item!(name: "Sack 2", slot_position: 3)
    assert_equal 4, cargo.occupied_slot_count

    9.times { |i| @bram.pack.add_item!(name: "Gear #{i}", slot_position: i + 1) }
    assert_equal 10, @bram.occupied_slot_count

    assert_raises(ActiveRecord::RecordInvalid) do
      greatsword.move_to!(target_container: @bram.pack, slot_position: 0)
    end
  end

  test "rolling stats produces 3d6 attributes with Base/Max/Current and 1d6 stamina without Base" do
    stats = Character.roll_stats

    %i[body agility control].each do |attr|
      assert_includes 3..18, stats[attr]
      assert_equal stats[attr], stats[:"#{attr}_base"]
      assert_equal stats[attr], stats[:"#{attr}_max"]
    end

    assert_includes 1..6, stats[:stamina]
    assert_equal stats[:stamina], stats[:stamina_max]
    assert_nil stats[:stamina_base]
  end

  test "adjusting character attributes and stamina clamps between 0 and max" do
    @bram.adjust_stat!(:body, -20)
    assert_equal 0, @bram.reload.body

    @bram.adjust_stat!(:body, 99)
    assert_equal @bram.body_max, @bram.reload.body

    @bram.adjust_stat!(:stamina, -2)
    assert_equal 3, @bram.reload.stamina
  end

  test "full 10-slot inventory overrides effective_stamina to 0 and restores previous stamina when freed" do
    @bram.adjust_stat!(:stamina, -1)
    assert_equal 4, @bram.reload.effective_stamina

    8.times { |i| @bram.pack.add_item!(name: "Gear #{i}", slot_position: i) }
    @bram.add_condition!(:wound)
    assert_not @bram.inventory_full?
    assert_equal 4, @bram.effective_stamina

    strain = @bram.add_condition!(:strain)
    assert @bram.inventory_full?
    assert_equal 0, @bram.effective_stamina
    assert_equal 4, @bram.stamina

    @bram.remove_condition!(strain.id)
    assert_not @bram.inventory_full?
    assert_equal 4, @bram.effective_stamina
  end

  test "wound and strain fill top-down, support 1..12 severity, source, and ruleset effects" do
    wound = @bram.add_condition!(:wound, value: 4, source: "cutting")
    strain = @bram.add_condition!(:strain, value: 8)

    assert_equal 0, wound.slot_position
    assert_equal 1, strain.slot_position

    assert wound.condition?
    assert wound.wound?
    assert_equal 4, wound.condition_value
    assert_equal "cutting", wound.condition_source
    assert_equal "Cutting", wound.condition_source_label
    assert_equal "Wound (4)", wound.display_name
    assert_equal "Serious", wound.condition_tier
    assert_equal "Heavy blood loss", wound.condition_injury
    assert_equal "Deprived until you rest for a few hours.", wound.condition_effect

    assert strain.strain?
    assert_equal 8, strain.condition_value
    assert_equal "stress", strain.condition_source
    assert_equal "Stress", strain.condition_source_label
    assert_equal "Strain (8)", strain.display_name
    assert_equal "Critical", strain.condition_tier
    assert_equal "Dissociation", strain.condition_injury
    assert_equal "Out of action, and catatonic in one hour without intervention.", strain.condition_effect

    @bram.update_condition!(wound.id, source: "crushing")
    assert_equal 4, wound.reload.condition_value
    assert_equal "crushing", wound.condition_source
    assert_equal "Serious", wound.condition_tier
    assert_equal "Internal bleeding", wound.condition_injury

    assert_not wound.update(condition_value: 12)
    assert_includes wound.errors[:condition_value], "cannot be changed after creation"
    assert_equal 4, wound.reload.condition_value

    assert_not strain.update(condition_value: 1)
    assert_includes strain.errors[:condition_value], "cannot be changed after creation"
    assert_equal 8, strain.reload.condition_value

    [ 0, 13, -1, 2.5, "abc" ].each do |bad_value|
      assert_raises(ActiveRecord::RecordInvalid) do
        @bram.add_condition!(:strain, value: bad_value)
      end
    end

    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.add_condition!(:wound, value: 1, source: "laser")
    end
  end

  test "wound and strain cannot be manually moved or swapped, but shift automatically for bulky items" do
    wound = @bram.add_condition!(:wound)
    strain = @bram.add_condition!(:strain)
    assert_equal 0, wound.slot_position
    assert_equal 1, strain.slot_position

    assert_raises(ActiveRecord::RecordInvalid) do
      wound.update_details!(name: "Renamed", bulky: false)
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      @car.add_condition!(:wound)
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      strain.move_to!(target_container: @car, slot_position: 0)
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      strain.move_to!(target_container: @bram.pack, petty: true)
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      wound.move_to!(target_container: @lyra.pack, slot_position: 0)
    end

    # Moving within own pack to an open slot is rejected
    assert_raises(ActiveRecord::RecordInvalid) do
      strain.move_to!(target_container: @bram.pack, slot_position: 5)
    end
    assert_equal 1, strain.reload.slot_position

    # Swapping onto a condition from within own pack or another container is rejected
    sword = @bram.pack.add_item!(name: "Sword", slot_position: 2)
    assert_raises(ActiveRecord::RecordInvalid) do
      sword.move_to!(target_container: @bram.pack, slot_position: 1)
    end
    assert_equal 2, sword.reload.slot_position
    assert_equal 1, strain.reload.slot_position

    car_item = @car.add_item!(name: "Toolkit", slot_position: 0)
    assert_raises(ActiveRecord::RecordInvalid) do
      car_item.move_to!(target_container: @bram.pack, slot_position: 0)
    end

    # Bulky item dropped at slot 0 shifts Wound automatically
    rifle = @bram.pack.add_item!(name: "Heavy Rifle", slot_position: 0, bulky: true)
    assert_equal [ 0, 1 ], rifle.reload.occupied_slots
    assert_not_equal 0, wound.reload.slot_position

    wound.trash!
    assert_not Item.exists?(wound.id)
  end

  test "container names must be unique per owner within a party (case-insensitive)" do
    duplicate = @party.containers.new(party: @party, name: "  car ", capacity: 4, kind: "custom")
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:name], "is already used by another container in this party"

    # Another party can still use the same container name
    other_party = parties(:rust_syndicate)
    other_car = other_party.containers.create!(party: other_party, name: "Car", capacity: 6, kind: "car")
    assert other_car.persisted?
  end

  test "character armor and buffer compute independently with base/bonus stacking and cap at 3" do
    assert_equal 0, @bram.armor
    assert_equal 0, @bram.buffer

    jacket = @bram.pack.add_item!(
      name: "Combat Jacket",
      slot_position: 0,
      item_category: "protection",
      armor_option: "1"
    )
    assert_not jacket.equipped?
    assert_equal 0, @bram.armor
    assert_equal 0, @bram.buffer

    jacket.set_equipped!(true)
    assert jacket.reload.equipped?
    assert_equal 1, @bram.armor
    assert_equal 0, @bram.buffer

    cyberdeck = @bram.pack.add_item!(
      name: "Kuang MK.1 Cyberdeck",
      slot_position: 1,
      bulky: true,
      item_category: "protection",
      buffer_option: "+1"
    )
    assert_equal 0, @bram.buffer
    cyberdeck.set_equipped!(true)
    assert_equal 1, @bram.armor
    assert_equal 1, @bram.buffer

    helm = @bram.pack.add_item!(
      name: "Helmet",
      slot_position: 3,
      item_category: "protection",
      armor_option: "+1",
      equipped: true
    )
    assert_equal 2, @bram.armor

    # Cyberware in pack does NOT count until installed
    subdermal = @bram.pack.add_item!(
      name: "Subdermal Armor",
      slot_position: 4,
      item_category: "cyberware",
      cyberware_subtypes: [ "protection" ],
      armor_option: "+1"
    )
    assert_not subdermal.equippable?
    assert_equal 2, @bram.armor

    subdermal.move_to!(target_container: @bram.installed_cyberware)
    assert subdermal.reload.always_equipped?
    assert subdermal.equipped?
    assert_equal 3, @bram.armor

    self_ice = @bram.installed_cyberware.add_item!(
      name: "Self ICE",
      item_category: "cyberware",
      cyberware_subtypes: [ "protection" ],
      buffer_option: "+3"
    )
    assert self_ice.always_equipped?
    assert self_ice.equipped?
    assert_equal 3, @bram.buffer

    self_ice.trash!
    cyberdeck.move_to!(target_container: @car, slot_position: 0)
    assert_not cyberdeck.reload.equipped?
    assert_equal 0, @bram.buffer

    jacket.destroy!
    helm.destroy!
    assert_equal 1, @bram.armor
  end

  test "installed cyberware container enforces cyberware-only items and reduces Max CTL by 1 per item" do
    assert_equal 9, @bram.max_stat("control")
    assert_equal 9, @bram.effective_stat("control")

    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.installed_cyberware.add_item!(name: "Crowbar", item_category: "gear")
    end

    pistol = @bram.pack.add_item!(name: "Pistol", slot_position: 0, item_category: "weapon", die_sides: 6)
    assert_raises(ActiveRecord::RecordInvalid) do
      pistol.move_to!(target_container: @bram.installed_cyberware)
    end

    @bram.installed_cyberware.add_item!(
      name: "Smartlink",
      item_category: "cyberware"
    )
    @bram.installed_cyberware.add_item!(
      name: "Kinetic Barrier",
      item_category: "cyberware",
      cyberware_subtypes: [ "protection", "weapon" ],
      armor_option: "+1",
      die_sides: 4
    )

    assert_equal 2, @bram.installed_cyberware_count
    assert_equal 7, @bram.max_stat("control")
    assert_equal 7, @bram.effective_stat("control")
    assert_equal 9, @bram.base_stat("control")

    @bram.adjust_stat!(:control, -2)
    assert_equal 5, @bram.reload.control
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

    dual_pistols = @bram.pack.add_item!(
      name: "Twin Pistols",
      slot_position: 5,
      item_category: "weapon",
      die_sides: 6,
      dual_wield: true
    )
    assert dual_pistols.dual_wield?
    assert_equal "d6+d6", dual_pistols.die_label

    dual_blades = @bram.installed_cyberware.add_item!(
      name: "Arm Blades",
      item_category: "cyberware",
      cyberware_subtypes: [ "weapon" ],
      die_sides: 8,
      dual_wield: true
    )
    assert dual_blades.dual_wield?
    assert_equal "d8+d8", dual_blades.die_label

    dual_pistols.update_details!(name: "Ping", item_category: "hack", die_sides: 4)
    assert_not dual_pistols.reload.dual_wield?
    assert_equal "d4", dual_pistols.die_label
  end

  test "fixed item tags are validated, preserved on partial edits, and stripped when toggled to petty in update_details!" do
    rifle = @bram.pack.add_item!(
      name: "Pulse Rifle",
      slot_position: 0,
      die_sides: 8,
      tag_names: [ "Autofire", " precise ", "autofire" ]
    )
    assert_equal %w[ autofire precise ], rifle.reload.tag_names

    rifle.update_details!(name: "Heavy Pulse Rifle", bulky: true)
    assert_equal %w[ autofire precise ], rifle.reload.tag_names

    rifle.update_details!(name: "Heavy Pulse Rifle", tag_names: [])
    assert_equal [], rifle.reload.tag_names

    rifle.update_details!(name: "Carbine", bulky: false, tag_names: %w[ slow blast ])
    assert_equal %w[ blast slow ], rifle.reload.tag_names

    gear_with_tags = @bram.pack.add_item!(name: "Toolkit", slot_position: 4, item_category: "gear", tag_names: %w[ slow ])
    assert_raises(ActiveRecord::RecordInvalid) do
      gear_with_tags.move_to!(target_container: @bram.pack, petty: true)
    end
    assert_not gear_with_tags.reload.petty?
    assert_equal %w[ slow ], gear_with_tags.tag_names
    assert_equal 4, gear_with_tags.slot_position

    gear_with_tags.update_details!(name: "Toolkit", petty: true)
    assert gear_with_tags.reload.petty?
    assert_equal [], gear_with_tags.tag_names
    assert_nil gear_with_tags.slot_position

    assert_raises(ActiveRecord::RecordInvalid) do
      rifle.move_to!(target_container: @bram.pack, petty: true)
    end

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

  test "conditions cannot have protection, die, uses, description, or tags" do
    wound = @bram.add_condition!(:wound)

    assert_raises(ActiveRecord::RecordInvalid) { wound.update!(armor_option: "1") }
    assert_raises(ActiveRecord::RecordInvalid) { wound.update!(buffer_option: "+1") }
    assert_raises(ActiveRecord::RecordInvalid) { wound.update!(die_sides: 6) }
    assert_raises(ActiveRecord::RecordInvalid) { wound.update!(uses_max: 3) }
    assert_raises(ActiveRecord::RecordInvalid) { wound.update!(description: "Ouch") }
    assert_raises(ActiveRecord::RecordInvalid) { wound.update!(tag_names: [ "slow" ]) }
  end

  test "item categories switch cleanly, support cyberware multi-subtypes and hacks, and validate required fields" do
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Missing Die", slot_position: 0, item_category: "weapon")
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Missing Hack Die", slot_position: 0, item_category: "hack")
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Missing Protection", slot_position: 0, item_category: "protection")
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Missing Uses", slot_position: 0, item_category: "consumable")
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Unknown Cat", slot_position: 0, item_category: "artifact")
    end

    hack = @bram.pack.add_item!(name: "Blackout", slot_position: 1, item_category: "hack", die_sides: 10)
    assert hack.hack?
    assert_equal "Hack", hack.category_label
    assert_equal 10, hack.die_sides

    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.installed_cyberware.add_item!(
        name: "Bad Trigger",
        item_category: "cyberware",
        cyberware_subtypes: [ "trigger" ],
        trigger_die_sides: 4
      )
    end

    cyber = @bram.installed_cyberware.add_item!(
      name: "Kinetic Barrier",
      item_category: "cyberware",
      cyberware_subtypes: %w[ weapon protection trigger ],
      die_sides: 4,
      armor_option: "+1",
      trigger_die_sides: 6,
      trigger_effect: "Increase to +2 Armor until your next turn."
    )
    assert cyber.cyberware?
    assert cyber.has_trigger?
    assert_equal "d6", cyber.trigger_die_label
    assert_equal %w[ weapon protection trigger ], cyber.cyberware_subtypes

    item = @bram.pack.add_item!(
      name: "Plate",
      slot_position: 0,
      item_category: "protection",
      armor_option: "2",
      description: "  Heavy plate armor  ",
      equipped: true
    )
    assert_equal "protection", item.item_category
    assert_equal "Protection", item.category_label
    assert_equal "Heavy plate armor", item.description
    assert_equal 3, @bram.armor

    item.update_details!(name: "Halberd", item_category: "weapon", die_sides: 10, tag_names: [ "slow" ])
    assert_equal "weapon", item.reload.item_category
    assert_not item.equipped?
    assert_nil item.armor_kind
    assert_nil item.armor_value
    assert_nil item.buffer_kind
    assert_nil item.buffer_value
    assert_equal 10, item.die_sides
    assert_equal 1, @bram.armor

    item.update_details!(name: "Rations", item_category: "consumable", uses_max: 3)
    assert_equal "consumable", item.reload.item_category
    assert_nil item.die_sides
    assert_equal 3, item.uses
    assert_equal 3, item.uses_max

    item.update_details!(name: "Crowbar", item_category: "gear", description: "   ")
    assert_equal "gear", item.reload.item_category
    assert_nil item.uses
    assert_nil item.uses_max
    assert_nil item.description

    assert_raises(ActiveRecord::RecordInvalid) do
      item.update_details!(name: "Too Long", description: "a" * 1001)
    end
  end

  test "preloaded pack and cyberware items serve slots, petty_items, armor, buffer, and max CTL without extra queries" do
    @bram.pack.add_item!(
      name: "Combat Jacket",
      slot_position: 0,
      item_category: "protection",
      armor_option: "1",
      tag_names: [ "slow" ],
      equipped: true
    )
    @bram.pack.add_item!(name: "Lighter", petty: true)
    @bram.installed_cyberware.add_item!(
      name: "Self ICE",
      item_category: "cyberware",
      cyberware_subtypes: [ "protection" ],
      buffer_option: "+1"
    )

    preloaded = Character.includes(pack: { items: :item_tags }, installed_cyberware: { items: :item_tags }).find(@bram.id)

    queries = []
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      next if payload[:name] == "SCHEMA"

      queries << payload[:sql]
    end

    begin
      assert_equal 10, preloaded.slots.size
      assert_equal 1, preloaded.petty_items.size
      assert_equal 1, preloaded.occupied_slot_count
      assert_equal 1, preloaded.armor
      assert_equal 1, preloaded.buffer
      assert_equal 8, preloaded.max_stat("control")
    ensure
      ActiveSupport::Notifications.unsubscribe(subscriber)
    end

    assert_empty queries
  end

  test "status_alert prioritizes Dead > Cyberpsychosis > Paralyzed > Encumbered > Exposed" do
    assert_nil @bram.status_alert

    @bram.update!(stamina: 0)
    assert_equal "Exposed", @bram.status_alert

    @bram.update!(agility: 0)
    assert_equal "Paralyzed", @bram.status_alert

    @bram.update!(control: 0)
    assert_equal "Cyberpsychosis", @bram.status_alert

    @bram.update!(body: 0)
    assert_equal "Dead", @bram.status_alert

    # Full pack triggers Encumbered even when stamina > 0, and outranks Exposed when stamina == 0
    @bram.update!(body: 14, control: 9, agility: 11, stamina: 0)
    10.times { |i| @bram.pack.add_item!(name: "Item #{i}", slot_position: i) }
    assert_equal "Encumbered", @bram.status_alert

    @bram.update!(stamina: 3)
    assert_equal "Encumbered", @bram.status_alert

    # Installed cyberware reducing max CTL to 0 triggers Cyberpsychosis over Encumbered
    9.times do |i|
      @bram.installed_cyberware.add_item!(name: "Implant #{i}", item_category: "cyberware")
    end
    assert_equal "Cyberpsychosis", @bram.status_alert
  end

  test "dual protection items and cyberware grant both armor and buffer independently with stacking and cap" do
    netsuit = @bram.pack.add_catalog_item!("onizuka-deepdive-netsuit", slot_position: 0, equipped: true)
    assert netsuit.armor?
    assert netsuit.buffer?
    assert_equal "1 Armor, 1 Buffer", netsuit.protection_label
    assert_equal 1, @bram.armor
    assert_equal 1, @bram.buffer

    # Base protection does not stack (Assault Suit 2 > Netsuit 1); bonus stacks additively up to 3
    @bram.pack.add_catalog_item!("helmet", slot_position: 1, equipped: true)
    @bram.pack.add_catalog_item!("assault-suit", slot_position: 2, equipped: true)
    @bram.pack.add_catalog_item!("kuang-mk1-cyberdeck", slot_position: 4, equipped: true)
    assert_equal 3, @bram.armor
    assert_equal 2, @bram.buffer

    netsuit.set_equipped!(false)
    assert_equal 3, @bram.armor
    assert_equal 1, @bram.buffer

    # Dual-protection installed cyberware contributes both and serves preloaded queries without extra SQL
    @bram.installed_cyberware.add_item!(
      name: "Hybrid Plating",
      item_category: "cyberware",
      cyberware_subtypes: [ "protection" ],
      armor_option: "+1",
      buffer_option: "+2"
    )
    preloaded = Character.includes(pack: { items: :item_tags }, installed_cyberware: { items: :item_tags }).find(@bram.id)
    queries = []
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      next if payload[:name] == "SCHEMA"

      queries << payload[:sql]
    end

    begin
      assert_equal 3, preloaded.armor
      assert_equal 3, preloaded.buffer
    ensure
      ActiveSupport::Notifications.unsubscribe(subscriber)
    end
    assert_empty queries
  end

  test "dual protection validations reject invalid options and clearing both defenses" do
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Bad Armor", slot_position: 0, item_category: "protection", armor_option: "4")
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.pack.add_item!(name: "Bad Buffer", slot_position: 0, item_category: "protection", buffer_option: "+0")
    end

    netsuit = @bram.pack.add_catalog_item!("onizuka-deepdive-netsuit", slot_position: 0)
    assert_raises(ActiveRecord::RecordInvalid) do
      netsuit.update_details!(name: "Empty Protection", item_category: "protection", armor_option: "", buffer_option: "")
    end

    netsuit.update_details!(name: "Armor Only Netsuit", item_category: "protection", armor_option: "1", buffer_option: "")
    assert netsuit.reload.armor?
    assert_not netsuit.buffer?
  end

  test "swapping a bulky cyberware item into an occupied slot of a full installed cyberware container treats it as 1 slot" do
    @bram.update!(control_max: Container::CYBERWARE_CAPACITY, control: Container::CYBERWARE_CAPACITY)
    Container::CYBERWARE_CAPACITY.times do |slot|
      @bram.installed_cyberware.add_item!(
        name: "Implant #{slot}",
        slot_position: slot,
        item_category: "cyberware"
      )
    end

    bulky_implant = @bram.pack.add_item!(
      name: "Heavy Rig",
      slot_position: 0,
      item_category: "cyberware",
      bulky: true
    )
    displaced = @bram.installed_cyberware.item_at(0)

    bulky_implant.move_to!(target_container: @bram.installed_cyberware, slot_position: 0)

    assert_equal @bram.installed_cyberware, bulky_implant.reload.container
    assert_equal 0, bulky_implant.slot_position
    assert_not bulky_implant.bulky?

    assert_equal @bram.pack, displaced.reload.container
    assert_equal 0, displaced.slot_position
  end

  test "failed move or swap restores in-memory slot_position after clearing slots for partial unique index" do
    item_a = @bram.pack.add_item!(name: "Item A", slot_position: 0)
    item_b = @bram.pack.add_item!(name: "Item B", slot_position: 1)

    item_a.name = ""
    assert_raises(ActiveRecord::RecordInvalid) do
      item_a.move_to!(target_container: @bram.pack, slot_position: 2)
    end
    assert_equal 0, item_a.slot_position
    assert_equal 0, item_a.reload.slot_position

    item_a.name = ""
    assert_raises(ActiveRecord::RecordInvalid) do
      item_a.move_to!(target_container: @bram.pack, slot_position: 1)
    end
    assert_equal 0, item_a.slot_position
    assert_equal 0, item_a.reload.slot_position
    assert_equal 1, item_b.reload.slot_position
  end

  test "installed cyberware allows up to 30 items and never exposes internal capacity in validation errors" do
    @bram.update!(control_max: Container::CYBERWARE_CAPACITY + 1, control: Container::CYBERWARE_CAPACITY + 1)
    30.times do |slot|
      @bram.installed_cyberware.add_item!(
        name: "Implant #{slot}",
        item_category: "cyberware"
      )
    end
    assert_equal 30, @bram.installed_cyberware_count

    add_error = assert_raises(ActiveRecord::RecordInvalid) do
      @bram.installed_cyberware.add_item!(
        name: "Overflow Implant",
        item_category: "cyberware"
      )
    end
    assert_equal [ "Could not install cyberware" ], add_error.record.errors.full_messages

    out_of_range_error = assert_raises(ActiveRecord::RecordInvalid) do
      @bram.installed_cyberware.add_item!(
        name: "Out of Range Implant",
        slot_position: 30,
        item_category: "cyberware"
      )
    end
    assert_equal [ "Could not install cyberware" ], out_of_range_error.record.errors.full_messages

    pack_implant = @bram.pack.add_item!(
      name: "Pack Implant",
      slot_position: 0,
      item_category: "cyberware"
    )
    move_error = assert_raises(ActiveRecord::RecordInvalid) do
      pack_implant.move_to!(target_container: @bram.installed_cyberware)
    end
    assert_equal [ "Could not install cyberware" ], move_error.record.errors.full_messages

    pack_implant.errors.clear
    slot_move_error = assert_raises(ActiveRecord::RecordInvalid) do
      pack_implant.move_to!(target_container: @bram.installed_cyberware, slot_position: 30)
    end
    assert_equal [ "Could not install cyberware" ], slot_move_error.record.errors.full_messages
  end

  test "cannot install cyberware once Max CTL is 0 while editing, repositioning, and uninstalling remain allowed" do
    assert @bram.can_install_cyberware?

    @bram.control_max.times do |slot|
      @bram.installed_cyberware.add_item!(
        name: "Implant #{slot}",
        slot_position: slot,
        item_category: "cyberware"
      )
    end

    assert_equal 0, @bram.max_stat("control")
    assert_not @bram.can_install_cyberware?

    add_error = assert_raises(ActiveRecord::RecordInvalid) do
      @bram.installed_cyberware.add_item!(
        name: "Overflow Implant",
        item_category: "cyberware"
      )
    end
    assert_equal [ "Cannot install cyberware when Max CTL is 0" ], add_error.record.errors.full_messages

    pack_implant = @bram.pack.add_item!(
      name: "Pack Implant",
      slot_position: 0,
      item_category: "cyberware"
    )
    move_error = assert_raises(ActiveRecord::RecordInvalid) do
      pack_implant.move_to!(target_container: @bram.installed_cyberware)
    end
    assert_equal [ "Cannot install cyberware when Max CTL is 0" ], move_error.record.errors.full_messages

    installed = @bram.installed_cyberware.item_at(0)
    installed.update_details!(name: "Updated Implant", item_category: "cyberware")
    assert_equal "Updated Implant", installed.reload.name

    installed.move_to!(target_container: @bram.installed_cyberware, slot_position: 15)
    assert_equal 15, installed.reload.slot_position

    installed.trash!
    assert_equal 1, @bram.max_stat("control")
    assert @bram.can_install_cyberware?

    # Fill the freed CTL slot, then restoring the trashed implant falls back out of Installed Cyberware
    pack_implant.move_to!(target_container: @bram.installed_cyberware)
    assert_equal 0, @bram.max_stat("control")

    installed.restore!(for_user: users(:alice))
    assert installed.reload.active?
    assert_not_equal @bram.installed_cyberware, installed.container
    assert installed.container.manageable_by?(users(:alice))

    # Uninstalling frees Max CTL and allows installing another implant
    pack_implant.move_to!(target_container: @bram.pack)
    assert @bram.can_install_cyberware?

    installed.move_to!(target_container: @bram.installed_cyberware)
    assert_equal @bram.installed_cyberware, installed.reload.container
  end

  test "install_cyberware! installs multiple items atomically and rolls back when exceeding Max CTL or capacity" do
    @bram.update!(control_max: 2, control: 2)
    implant_a = @bram.pack.add_item!(name: "Implant A", slot_position: 0, item_category: "cyberware")
    implant_b = @bram.pack.add_item!(name: "Implant B", slot_position: 1, item_category: "cyberware")
    implant_c = @car.add_item!(name: "Implant C", slot_position: 0, item_category: "cyberware")

    exceed_ctl_error = assert_raises(ActiveRecord::RecordInvalid) do
      @bram.install_cyberware!([ implant_a, implant_b, implant_c ])
    end
    assert_equal [ "Can install at most 2 more cyberware before Max CTL reaches 0" ], exceed_ctl_error.record.errors.full_messages
    assert_equal @bram.pack, implant_a.reload.container
    assert_equal @bram.pack, implant_b.reload.container
    assert_equal @car, implant_c.reload.container

    @bram.install_cyberware!([ implant_a, implant_c ])
    assert_equal @bram.installed_cyberware, implant_a.reload.container
    assert_equal @bram.installed_cyberware, implant_c.reload.container
    assert_equal 0, @bram.max_stat("control")

    # Exceeding hidden 30-slot ceiling rolls back the entire batch
    @bram.update!(control_max: Container::CYBERWARE_CAPACITY + 2, control: Container::CYBERWARE_CAPACITY + 2)
    27.times do |i|
      @bram.installed_cyberware.add_item!(name: "Filler #{i}", item_category: "cyberware")
    end
    implant_d = @car.add_item!(name: "Implant D", slot_position: 1, item_category: "cyberware")

    capacity_error = assert_raises(ActiveRecord::RecordInvalid) do
      @bram.install_cyberware!([ implant_b, implant_d ])
    end
    assert_equal [ "Could not install cyberware" ], capacity_error.record.errors.full_messages
    assert_equal @bram.pack, implant_b.reload.container
    assert_equal @car, implant_d.reload.container
  end

  test "destroy_and_trash_items! clears equipped flag on trashed items" do
    jacket = @car.add_item!(name: "Combat Jacket", slot_position: 0, item_category: "protection", armor_option: "1")
    jacket.update_column(:equipped, true)

    @car.destroy_and_trash_items!

    jacket.reload
    assert jacket.trashed?
    assert_nil jacket.container_id
    assert_not jacket.equipped?
  end

  test "add_item! and update_details! accept attributes hashes as well as keyword arguments" do
    medkit = @bram.pack.add_item!({ "name" => "Medkit", "item_category" => "consumable", "uses_max" => "3", "slot_position" => "0" })
    assert_equal "Medkit", medkit.name
    assert_equal 3, medkit.uses
    assert_equal 3, medkit.uses_max
    assert_equal 0, medkit.slot_position

    medkit.update_details!({ "name" => "Trauma Kit", "item_category" => "consumable", "uses_max" => "2", "tag_names" => [ "concealed" ] })
    medkit.reload
    assert_equal "Trauma Kit", medkit.name
    assert_equal 2, medkit.uses
    assert_equal 2, medkit.uses_max
    assert_equal [ "concealed" ], medkit.tag_names
  end
end
