class AlignWithHardwareRpgRuleset < ActiveRecord::Migration[8.1]
  def up
    rename_column :characters, :strength, :body
    rename_column :characters, :strength_max, :body_max
    rename_column :characters, :dexterity, :agility
    rename_column :characters, :dexterity_max, :agility_max
    rename_column :characters, :willpower, :control
    rename_column :characters, :willpower_max, :control_max
    rename_column :characters, :hp, :stamina
    rename_column :characters, :hp_max, :stamina_max

    add_column :characters, :body_base, :integer, default: 10, null: false
    add_column :characters, :agility_base, :integer, default: 10, null: false
    add_column :characters, :control_base, :integer, default: 10, null: false

    execute <<~SQL
      UPDATE characters
      SET body_base = body_max,
          agility_base = agility_max,
          control_base = control_max
    SQL

    rename_column :items, :armor_kind, :protection_kind
    rename_column :items, :armor_value, :protection_value

    add_column :items, :protection_type, :string
    add_column :items, :item_category, :string
    add_column :items, :cyberware_utility, :boolean, default: false, null: false
    add_column :items, :condition_source, :string

    execute <<~SQL
      UPDATE items
      SET protection_type = 'armor'
      WHERE protection_value IS NOT NULL
    SQL

    execute <<~SQL
      UPDATE items
      SET item_category = CASE
        WHEN condition_kind IS NOT NULL THEN NULL
        WHEN protection_value IS NOT NULL THEN 'protection'
        WHEN die_sides IS NOT NULL THEN 'weapon'
        WHEN uses_max IS NOT NULL THEN 'consumable'
        ELSE 'gear'
      END
    SQL

    execute <<~SQL
      UPDATE items
      SET condition_source = 'gunshot'
      WHERE condition_kind = 'wound' AND condition_source IS NULL
    SQL

    execute <<~SQL
      UPDATE items
      SET condition_source = 'stress'
      WHERE condition_kind = 'strain' AND condition_source IS NULL
    SQL

    execute <<~SQL
      INSERT INTO containers (party_id, owner_type, owner_id, name, capacity, kind, position, created_at, updated_at)
      SELECT c.party_id, 'Character', c.id, 'Installed Cyberware', 20, 'cyberware', 1, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM characters c
      WHERE NOT EXISTS (
        SELECT 1
        FROM containers k
        WHERE k.owner_type = 'Character'
          AND k.owner_id = c.id
          AND k.kind = 'cyberware'
      )
    SQL
  end

  def down
    execute <<~SQL
      DELETE FROM containers
      WHERE owner_type = 'Character' AND kind = 'cyberware'
    SQL

    remove_column :items, :condition_source
    remove_column :items, :cyberware_utility
    remove_column :items, :item_category
    remove_column :items, :protection_type

    rename_column :items, :protection_value, :armor_value
    rename_column :items, :protection_kind, :armor_kind

    remove_column :characters, :control_base
    remove_column :characters, :agility_base
    remove_column :characters, :body_base

    rename_column :characters, :stamina_max, :hp_max
    rename_column :characters, :stamina, :hp
    rename_column :characters, :control_max, :willpower_max
    rename_column :characters, :control, :willpower
    rename_column :characters, :agility_max, :dexterity_max
    rename_column :characters, :agility, :dexterity
    rename_column :characters, :body_max, :strength_max
    rename_column :characters, :body, :strength
  end
end
