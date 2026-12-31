require "test_helper"

class CharacterProfileTest < ActiveSupport::TestCase
  test "trait tables contain 8 traits with 10 entries each" do
    assert_equal 8, Character::Traits::TRAITS.size
    Character::Traits::TRAITS.each do |trait|
      entries = Character::Traits::TRAIT_TABLES.fetch(trait)
      assert_equal 10, entries.size, "Expected #{trait} table to have 10 entries"
      assert entries.all?(&:present?)
    end
  end

  test "roll helpers stay within ruleset bounds" do
    20.times do
      assert_includes 3..18, Character.roll_attribute
      assert_includes 1..6, Character.roll_stamina
      creds = Character.roll_creds
      assert_includes 60..360, creds
      assert_equal 0, creds % 20
      assert_includes 12..50, Character.roll_age
      assert_includes Background.keys, Character.roll_background
    end

    profile = Character.roll_profile
    assert_includes 3..18, profile[:body_base]
    assert_includes 1..6, profile[:stamina_max]
    assert_includes 60..360, profile[:gold]
    assert_includes 12..50, profile[:age]
    assert_includes Background.keys, profile[:background]
    Character::Traits::TRAITS.each do |trait|
      assert_includes Character::Traits::TRAIT_TABLES[trait], profile[trait.to_sym]
    end
  end

  test "update_profile syncs undamaged stats, clamps lowered stats, and respects installed cyberware" do
    bram = characters(:bram)
    bram.installed_cyberware.add_catalog_item!("cybereyes")
    bram.installed_cyberware.add_catalog_item!("smartlink")
    # Control base 9, 2 cyberware -> max_stat("control") == 7; set current control to 7 (at effective max)
    bram.update!(control: 7)

    assert bram.update_profile(control_base: 12, stamina_max: 8)
    assert_equal 12, bram.control_base
    assert_equal 12, bram.control_max
    assert_equal 10, bram.max_stat("control")
    assert_equal 10, bram.control
    assert_equal 8, bram.stamina_max
    assert_equal 8, bram.stamina

    # Lower control_base to 5 -> effective max 3 -> current control clamped to 3
    assert bram.update_profile(control_base: 5)
    assert_equal 5, bram.control_max
    assert_equal 3, bram.max_stat("control")
    assert_equal 3, bram.control
  end

  test "background, age, and all 8 default traits are required and background validates against catalog" do
    party = parties(:iron_lanterns)
    character = party.build_character_for(
      user: users(:alice),
      name: "Incomplete",
      body_base: 10,
      agility_base: 10,
      control_base: 10,
      stamina_max: 4,
      gold: 100
    )

    assert_not character.valid?
    assert_equal [ "can't be blank" ], character.errors[:background]
    assert_equal [ "can't be blank" ], character.errors[:age]
    Character::Traits::TRAITS.each do |trait|
      assert_includes character.errors[trait], "can't be blank"
    end

    character = party.build_character_for(
      user: users(:alice),
      **Character.roll_traits,
      age: 25,
      background: "hacker_elite",
      name: "Invalid BG",
      body_base: 10,
      agility_base: 10,
      control_base: 10,
      stamina_max: 4,
      gold: 100
    )
    assert_not character.valid?
    assert_equal [ "is not included in the list" ], character.errors[:background]

    bram = characters(:bram)
    bram.background = "  STREET_KID  "
    assert_equal "street_kid", bram.background
    assert_equal "Street Kid", bram.background_name
    assert_equal Background.find!("street_kid").description, bram.background_description
  end

  test "custom_trait_list_items and bond_list_items strip whitespace and ensure trailing period" do
    bram = characters(:bram)
    bram.character_traits.create!(value: "  Orbital Dock 7  ", position: 0)
    bram.character_traits.create!(value: "  Already punctuated.  ", position: 1)
    bram.character_bonds.create!(name: "Lyra", description: "  Protects Lyra  ", position: 1)
    bram.character_bonds.create!(name: "Fixer Rook", description: "  Owes Fixer Rook.  ", position: 0)

    assert_equal [ "Orbital Dock 7.", "Already punctuated." ], bram.custom_trait_list_items
    assert_equal [ "Fixer Rook", "Lyra" ], bram.bond_list_items
  end

  test "base attributes enforce 3d6 bounds (3..18) while *_max remains independent" do
    party = parties(:iron_lanterns)

    [ 3, 18 ].each do |valid_value|
      character = party.build_character_for(
        user: users(:alice),
        **Character.roll_traits,
        age: 25,
        background: "corpo",
        name: "Valid #{valid_value}",
        body_base: valid_value,
        agility_base: valid_value,
        control_base: valid_value,
        stamina_max: 4,
        gold: 100
      )
      assert character.valid?, "Expected #{valid_value} to be valid: #{character.errors.full_messages.join(', ')}"
      assert_equal valid_value, character.body_max
      assert_equal valid_value, character.agility_max
      assert_equal valid_value, character.control_max
    end

    [ 2, 19 ].each do |invalid_value|
      character = party.build_character_for(
        user: users(:alice),
        **Character.roll_traits,
        age: 25,
        background: "corpo",
        name: "Invalid #{invalid_value}",
        body_base: invalid_value,
        agility_base: invalid_value,
        control_base: invalid_value,
        stamina_max: 4,
        gold: 100
      )
      assert_not character.valid?
      assert character.errors[:body_base].any?
      assert character.errors[:agility_base].any?
      assert character.errors[:control_base].any?
      assert_empty character.errors[:body_max]
      assert_empty character.errors[:agility_max]
      assert_empty character.errors[:control_max]
      assert_empty character.errors[:body]
      assert_empty character.errors[:agility]
      assert_empty character.errors[:control]
    end

    # Existing record: out-of-range base attributes fail without corrupting *_max or current stats
    bram = characters(:bram)
    bram.update!(body: 10, body_max: 14, agility: 11, agility_max: 11, control: 9, control_max: 9)

    [ 2, 19 ].each do |invalid_value|
      assert_not bram.update_profile(body_base: invalid_value, agility_base: invalid_value, control_base: invalid_value)
      assert bram.errors[:body_base].any?
      assert bram.errors[:agility_base].any?
      assert bram.errors[:control_base].any?
      assert_equal 14, bram.body_max
      assert_equal 10, bram.body
      assert_equal 11, bram.agility_max
      assert_equal 11, bram.agility
      assert_equal 9, bram.control_max
      assert_equal 9, bram.control
      bram.reload
    end

    # *_max can exceed 18 independently of the 3..18 base attribute cap (e.g. Full Body Conversion)
    bram.body_base = 18
    bram.body_max = 19
    bram.body = 19
    assert bram.valid?, "Expected body_max=19 to remain valid: #{bram.errors.full_messages.join(', ')}"
  end

  test "custom traits normalize, enforce fixed Custom label, order, and appear in custom_trait_list_items" do
    bram = characters(:bram)

    second = bram.character_traits.create!(label: "Origin", value: "  Orbital Dock 7  ", position: 2)
    first = bram.character_traits.create!(value: "Spark.", position: 1)

    assert_equal "Custom", second.label
    assert_equal "Custom", first.label
    assert_equal "Orbital Dock 7.", second.value
    assert_equal "Spark.", first.value
    assert_equal [ first, second ], bram.character_traits.reload.to_a

    assert_equal [
      "Spark.",
      "Orbital Dock 7."
    ], bram.custom_trait_list_items

    too_long = "x" * 81
    invalid = bram.character_traits.build(value: too_long)
    assert_not invalid.valid?
    assert_includes invalid.errors[:value], "is too long (maximum is 80 characters)"
  end

  test "nested custom traits ignore blank new rows, validate cleared persisted rows, and touch character and party" do
    bram = characters(:bram)
    party = bram.party
    original_party_updated_at = party.updated_at

    travel 2.seconds do
      assert bram.update_profile(
        character_traits_attributes: [
          { value: "" },
          { value: "   " },
          { value: "Belter accent" }
        ]
      )
    end

    assert_equal 1, bram.character_traits.count
    trait = bram.character_traits.first
    assert_equal "Custom", trait.label
    assert_equal "Belter accent.", trait.value
    assert_operator party.reload.updated_at, :>, original_party_updated_at

    # Clearing persisted row without _destroy fails validation
    assert_not bram.update_profile(
      character_traits_attributes: [
        { id: trait.id, value: "" }
      ]
    )
    assert_includes bram.errors.full_messages, "Character traits value can't be blank"
    bram.reload

    # Destroying persisted row removes it and touches party
    party_updated_before_destroy = party.reload.updated_at
    travel 5.seconds do
      assert bram.update_profile(
        character_traits_attributes: [
          { id: trait.id, _destroy: "1" }
        ]
      )
    end
    assert_equal 0, bram.character_traits.count
    assert_operator party.reload.updated_at, :>, party_updated_before_destroy
  end

  test "character_bonds normalize name as-is and optional description with trailing period, touch character and party, and reject blank rows" do
    bram = characters(:bram)
    party = bram.party
    original_party_updated_at = party.updated_at

    travel 1.minute do
      bram.update!(
        character_bonds_attributes: [
          { name: "   ", description: "   " },
          { name: "  Syndicate  ", description: "  Debtor to Syndicate  ", position: 0 },
          { name: "  Sister  ", description: "   ", position: 1 }
        ]
      )
    end

    bonds = bram.character_bonds.reload.to_a
    assert_equal [ "Syndicate", "Sister" ], bonds.map(&:name)
    assert_equal [ "Debtor to Syndicate.", nil ], bonds.map(&:description)
    assert_operator party.reload.updated_at, :>, original_party_updated_at

    too_long_desc = bram.character_bonds.build(name: "Rook", description: "a" * 301)
    assert_not too_long_desc.valid?
    assert_includes too_long_desc.errors[:description], "is too long (maximum is 300 characters)"

    too_long_name = bram.character_bonds.build(name: "a" * 121)
    assert_not too_long_name.valid?
    assert_includes too_long_name.errors[:name], "is too long (maximum is 120 characters)"

    blank_name = bram.character_bonds.build(name: "   ", description: "Some detail")
    assert_not blank_name.valid?
    assert_includes blank_name.errors[:name], "can't be blank"
  end

  test "character_bonds initialize value and value_max to effective Max CTL, clamp adjust!, validate bounds, and preserve values on edit" do
    bram = characters(:bram) # control_base 9, control_max 9
    party = bram.party
    bram.installed_cyberware.add_catalog_item!("cybereyes")
    bram.installed_cyberware.items.reset
    assert_equal 8, bram.max_stat("control")

    bond = bram.character_bonds.create!(name: "Fixer Rook", description: "Owes Fixer Rook", position: 0)
    assert_equal 8, bond.value
    assert_equal 8, bond.value_max

    original_party_updated_at = party.reload.updated_at
    travel 2.seconds do
      bond.adjust!(-3)
    end
    assert_equal 5, bond.reload.value
    assert_equal 8, bond.value_max
    assert_operator party.reload.updated_at, :>, original_party_updated_at

    bond.adjust!(-99)
    assert_equal 0, bond.reload.value

    bond.adjust!(99)
    assert_equal 8, bond.reload.value

    bond.value = 9
    assert_not bond.valid?
    assert_includes bond.errors[:value], "cannot exceed max (8)"

    bond.value = -1
    assert_not bond.valid?

    # Installing another implant lowers Max CTL to 7, but existing bond retains its initialized ceiling and current value
    bram.installed_cyberware.add_catalog_item!("smartlink")
    bram.installed_cyberware.items.reset
    assert_equal 7, bram.max_stat("control")

    bond.reload
    bond.update!(name: "Fixer Rook", description: "Owes Fixer Rook a big favor")
    assert_equal 8, bond.reload.value
    assert_equal 8, bond.value_max

    # A new bond created at Max CTL 0 initializes to 0 / Max 0
    bram.update_profile(control_base: 3)
    bram.update!(control: 1)
    assert_equal 1, bram.max_stat("control")
    bram.installed_cyberware.add_catalog_item!("self-ice")
    bram.installed_cyberware.items.reset
    assert_equal 0, bram.max_stat("control")

    zero_bond = bram.character_bonds.create!(name: "Burned contact", position: 1)
    assert_equal 0, zero_bond.value
    assert_equal 0, zero_bond.value_max
    assert_nil zero_bond.description
  end
end
