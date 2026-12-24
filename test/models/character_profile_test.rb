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
    end

    profile = Character.roll_profile
    assert_includes 3..18, profile[:body_base]
    assert_includes 1..6, profile[:stamina_max]
    assert_includes 60..360, profile[:gold]
    assert_includes 12..50, profile[:age]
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

  test "trait_list_items and bond_list_items format age, traits, and multi-line bonds" do
    bram = characters(:bram)
    bram.update!(
      age: 31,
      physique: "Athletic",
      virtue: "Honorable",
      bond: "Owes Fixer Rook.\n\nProtects Lyra."
    )

    assert_equal [
      [ "Age", "31", true ],
      [ "Physique", "Athletic", false ],
      [ "Virtue", "Honorable", false ]
    ], bram.trait_list_items

    assert_equal [ "Owes Fixer Rook.", "Protects Lyra." ], bram.bond_list_items
  end

  test "base attributes enforce 3d6 bounds (3..18) while *_max remains independent" do
    party = parties(:iron_lanterns)

    [ 3, 18 ].each do |valid_value|
      character = party.build_character_for(
        user: users(:alice),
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
end
