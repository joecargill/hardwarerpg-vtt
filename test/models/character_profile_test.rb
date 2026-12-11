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
end
