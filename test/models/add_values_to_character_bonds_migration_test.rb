require "test_helper"
require Rails.root.join("db/migrate/20261231130000_add_values_to_character_bonds")

class AddValuesToCharacterBondsMigrationTest < ActiveSupport::TestCase
  test "up backfills existing character_bonds with effective Max CTL and enforces NOT NULL" do
    migration = AddValuesToCharacterBonds.new
    bram = characters(:bram) # control_max 9
    lyra = characters(:lyra) # control_max 12

    lyra.installed_cyberware.add_catalog_item!("cybereyes")
    lyra.installed_cyberware.add_catalog_item!("smartlink")
    lyra.installed_cyberware.items.reset
    assert_equal 10, lyra.max_stat("control")

    bram_bond = bram.character_bonds.create!(description: "Owes Fixer Rook.", position: 0)
    lyra_bond = lyra.character_bonds.create!(description: "Protects Bram.", position: 0)

    migration.suppress_messages do
      migration.down
      CharacterBond.reset_column_information
      assert_not CharacterBond.column_names.include?("value")

      migration.up
      CharacterBond.reset_column_information
    end

    bram_bond.reload
    lyra_bond.reload
    assert_equal [ 9, 9 ], [ bram_bond.value, bram_bond.value_max ]
    assert_equal [ 10, 10 ], [ lyra_bond.value, lyra_bond.value_max ]
    assert_not CharacterBond.columns_hash.fetch("value").null
    assert_not CharacterBond.columns_hash.fetch("value_max").null
  ensure
    unless CharacterBond.column_names.include?("value")
      migration.suppress_messages { migration.up }
    end
    CharacterBond.reset_column_information
  end
end
