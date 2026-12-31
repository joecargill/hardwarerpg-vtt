require "test_helper"

class SeedsTest < ActiveSupport::TestCase
  test "db/seeds.rb populates age, traits, custom traits, and bonds consistently with DemoSandbox" do
    Rails.application.load_seed

    jackals = Party.find_by!(name: "The Neon Jackals", demo: false)
    drifters = Party.find_by!(name: "The Chrome Drifters", demo: false)
    demo_party = DemoSandbox.party

    assert_equal 3, jackals.characters.count
    assert_equal 1, drifters.characters.count

    {
      jackals.characters.find_by!(name: "Tomasz Kowalski") => 3,
      jackals.characters.find_by!(name: "Naomi Sato") => 3,
      jackals.characters.find_by!(name: "Elena Vance") => 3,
      drifters.characters.find_by!(name: "Marcus Delgado") => 2
    }.each do |character, expected_bond_count|
      assert_includes Background.keys, character.background
      assert_includes 12..50, character.age
      Character::Traits::TRAITS.each do |trait|
        assert_includes Character::Traits::TRAIT_TABLES.fetch(trait), character.public_send(trait)
      end

      assert_equal 2, character.character_traits.count
      assert character.character_traits.all? { |t| t.label == CharacterTrait::DEFAULT_LABEL }
      assert_equal expected_bond_count, character.character_bonds.count
      assert character.character_bonds.all? { |b| b.value == character.max_stat("control") && b.value_max == character.max_stat("control") }
    end

    [ "Tomasz Kowalski", "Naomi Sato", "Elena Vance" ].each do |name|
      seeded = jackals.characters.find_by!(name: name)
      demo = demo_party.characters.find_by!(name: name)

      assert_equal demo.background, seeded.background
      assert_equal demo.age, seeded.age
      Character::Traits::TRAITS.each do |trait|
        assert_equal demo.public_send(trait), seeded.public_send(trait)
      end
      assert_equal demo.custom_trait_list_items, seeded.custom_trait_list_items
      assert_equal demo.bond_list_items, seeded.bond_list_items
      assert_equal demo.character_bonds.pluck(:name, :description, :value, :value_max),
                   seeded.character_bonds.pluck(:name, :description, :value, :value_max)
    end
  end

  test "db/seeds.rb is idempotent and backfills empty traits and bonds without overwriting manual edits" do
    Rails.application.load_seed

    jackals = Party.find_by!(name: "The Neon Jackals", demo: false)
    drifters = Party.find_by!(name: "The Chrome Drifters", demo: false)
    tomasz = jackals.characters.find_by!(name: "Tomasz Kowalski")
    naomi = jackals.characters.find_by!(name: "Naomi Sato")
    delgado = drifters.characters.find_by!(name: "Marcus Delgado")

    assert_no_difference [ -> { Character.count }, -> { CharacterTrait.count }, -> { CharacterBond.count } ] do
      Rails.application.load_seed
    end

    tomasz.character_traits.destroy_all
    tomasz.character_bonds.destroy_all
    delgado.character_traits.destroy_all
    delgado.character_bonds.destroy_all

    naomi.character_traits.destroy_all
    naomi.character_bonds.destroy_all
    naomi.character_traits.create!(value: "Manual custom trait", position: 0)
    naomi.character_bonds.create!(name: "Manual Bond", description: "Manual custom bond", position: 0)

    Rails.application.load_seed

    assert_equal 2, tomasz.reload.character_traits.count
    assert_equal 3, tomasz.character_bonds.count
    assert_equal 2, delgado.reload.character_traits.count
    assert_equal 2, delgado.character_bonds.count

    assert_equal [ "Manual custom trait." ], naomi.reload.custom_trait_list_items
    assert_equal [ "Manual Bond" ], naomi.bond_list_items
  end
end
