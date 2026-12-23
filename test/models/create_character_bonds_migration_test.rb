require "test_helper"
require Rails.root.join("db/migrate/20261223155000_create_character_bonds")

class CreateCharacterBondsMigrationTest < ActiveSupport::TestCase
  test "up splits multi-line characters.bond into ordered character_bonds and down restores it" do
    migration = CreateCharacterBonds.new
    bram = characters(:bram)
    lyra = characters(:lyra)

    migration.suppress_messages do
      migration.down
      CreateCharacterBonds::MigrationCharacter.reset_column_information

      CreateCharacterBonds::MigrationCharacter.where(id: bram.id).update_all(
        bond: "  Owes Fixer Rook.  \n\n  Protects Lyra.  \n   \nHunted by CorpSec."
      )
      CreateCharacterBonds::MigrationCharacter.where(id: lyra.id).update_all(bond: "   \n  ")

      migration.up
      Character.reset_column_information
      CharacterBond.reset_column_information
    end

    assert_not Character.column_names.include?("bond")
    assert_equal [
      [ "Owes Fixer Rook.", 0 ],
      [ "Protects Lyra.", 1 ],
      [ "Hunted by CorpSec.", 2 ]
    ], bram.character_bonds.reload.ordered.pluck(:description, :position)
    assert_empty lyra.character_bonds.reload
  ensure
    unless CharacterBond.table_exists?
      migration.suppress_messages { migration.up }
    end
    Character.reset_column_information
    CharacterBond.reset_column_information
  end
end
