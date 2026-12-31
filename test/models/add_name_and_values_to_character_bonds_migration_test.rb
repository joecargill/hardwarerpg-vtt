require "test_helper"
require Rails.root.join("db/migrate/20261231130000_add_name_and_values_to_character_bonds")

class AddNameAndValuesToCharacterBondsMigrationTest < ActiveSupport::TestCase
  test "up backfills name, nullable description, and effective Max CTL values and enforces NOT NULL" do
    migration = AddNameAndValuesToCharacterBonds.new
    bram = characters(:bram) # control_max 9
    lyra = characters(:lyra) # control_max 12

    lyra.installed_cyberware.add_catalog_item!("cybereyes")
    lyra.installed_cyberware.add_catalog_item!("smartlink")
    lyra.installed_cyberware.items.reset
    assert_equal 10, lyra.max_stat("control")

    bram_bond = bram.character_bonds.create!(name: "Fixer Rook", description: "Owes Fixer Rook.", position: 0)
    lyra_bond = lyra.character_bonds.create!(name: "Bram", description: nil, position: 0)

    migration.suppress_messages do
      migration.down
      CharacterBond.reset_column_information
      assert_not CharacterBond.column_names.include?("name")
      assert_not CharacterBond.column_names.include?("value")
      assert_equal "Bram.", lyra_bond.reload.description

      migration.up
      CharacterBond.reset_column_information
    end

    bram_bond.reload
    lyra_bond.reload
    assert_equal [ "Owes Fixer Rook", nil, 9, 9 ], [ bram_bond.name, bram_bond.description, bram_bond.value, bram_bond.value_max ]
    assert_equal [ "Bram", nil, 10, 10 ], [ lyra_bond.name, lyra_bond.description, lyra_bond.value, lyra_bond.value_max ]
    assert_not CharacterBond.columns_hash.fetch("name").null
    assert CharacterBond.columns_hash.fetch("description").null
    assert_not CharacterBond.columns_hash.fetch("value").null
    assert_not CharacterBond.columns_hash.fetch("value_max").null
  ensure
    unless CharacterBond.column_names.include?("value")
      migration.suppress_messages { migration.up }
    end
    CharacterBond.reset_column_information
  end
end
