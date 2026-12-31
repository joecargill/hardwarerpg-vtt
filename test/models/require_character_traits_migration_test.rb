require "test_helper"
require Rails.root.join("db/migrate/20261224173000_require_character_traits_and_normalize_punctuation")

class RequireCharacterTraitsAndNormalizePunctuationTest < ActiveSupport::TestCase
  test "up backfills missing age and traits, normalizes custom traits and bonds with trailing period, and enforces NOT NULL" do
    migration = RequireCharacterTraitsAndNormalizePunctuation.new
    bram = characters(:bram)

    migration.suppress_messages do
      migration.down
      RequireCharacterTraitsAndNormalizePunctuation::MigrationCharacter.reset_column_information
      RequireCharacterTraitsAndNormalizePunctuation::MigrationCharacterTrait.reset_column_information
      RequireCharacterTraitsAndNormalizePunctuation::MigrationCharacterBond.reset_column_information

      RequireCharacterTraitsAndNormalizePunctuation::MigrationCharacter.where(id: bram.id).update_all(
        age: nil,
        physique: nil,
        skin: "",
        hair: nil,
        face: nil,
        speech: nil,
        clothing: nil,
        virtue: nil,
        vice: nil
      )

      trait = RequireCharacterTraitsAndNormalizePunctuation::MigrationCharacterTrait.create!(
        character_id: bram.id,
        label: "Origin",
        value: "  Orbital Dock 7  ",
        position: 0
      )
      bond = RequireCharacterTraitsAndNormalizePunctuation::MigrationCharacterBond.create!(
        character_id: bram.id,
        name: "Fixer Rook",
        description: "  Owes Fixer Rook  ",
        position: 0,
        value: 9,
        value_max: 9
      )

      migration.up
      Character.reset_column_information
      CharacterTrait.reset_column_information
      CharacterBond.reset_column_information

      assert_equal [ "Custom", "Orbital Dock 7." ], [ trait.reload.label, trait.value ]
      assert_equal "Owes Fixer Rook.", bond.reload.description
    end

    bram.reload
    assert_includes 12..50, bram.age
    Character::Traits::TRAITS.each do |trait_name|
      assert_includes Character::Traits::TRAIT_TABLES[trait_name], bram.public_send(trait_name)
    end

    age_col = Character.columns_hash.fetch("age")
    assert_not age_col.null
    Character::Traits::TRAITS.each do |trait_name|
      assert_not Character.columns_hash.fetch(trait_name).null, "Expected #{trait_name} to be NOT NULL"
    end
  ensure
    if Character.columns_hash.fetch("age").null
      migration.suppress_messages { migration.up }
    end
    Character.reset_column_information
    CharacterTrait.reset_column_information
    CharacterBond.reset_column_information
  end
end
