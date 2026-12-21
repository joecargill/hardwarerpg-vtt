class SplitItemProtectionIntoArmorAndBuffer < ActiveRecord::Migration[8.1]
  def up
    add_column :items, :armor_kind, :string
    add_column :items, :armor_value, :integer
    add_column :items, :buffer_kind, :string
    add_column :items, :buffer_value, :integer

    execute <<~SQL
      UPDATE items
      SET armor_kind = protection_kind,
          armor_value = protection_value
      WHERE protection_type = 'armor'
        AND protection_kind IS NOT NULL
        AND protection_value IS NOT NULL
    SQL

    execute <<~SQL
      UPDATE items
      SET buffer_kind = protection_kind,
          buffer_value = protection_value
      WHERE protection_type = 'buffer'
        AND protection_kind IS NOT NULL
        AND protection_value IS NOT NULL
    SQL

    execute <<~SQL
      UPDATE items
      SET buffer_kind = 'base',
          buffer_value = 1
      WHERE name = 'Onizuka Deepdive Netsuit'
        AND item_category = 'protection'
        AND armor_kind = 'base'
        AND armor_value = 1
        AND buffer_kind IS NULL
        AND buffer_value IS NULL
    SQL

    remove_column :items, :protection_type, :string
    remove_column :items, :protection_kind, :string
    remove_column :items, :protection_value, :integer
  end

  def down
    add_column :items, :protection_type, :string
    add_column :items, :protection_kind, :string
    add_column :items, :protection_value, :integer

    execute <<~SQL
      UPDATE items
      SET protection_type = 'armor',
          protection_kind = armor_kind,
          protection_value = armor_value
      WHERE armor_kind IS NOT NULL
        AND armor_value IS NOT NULL
    SQL

    execute <<~SQL
      UPDATE items
      SET protection_type = 'buffer',
          protection_kind = buffer_kind,
          protection_value = buffer_value
      WHERE armor_value IS NULL
        AND buffer_kind IS NOT NULL
        AND buffer_value IS NOT NULL
    SQL

    remove_column :items, :armor_kind, :string
    remove_column :items, :armor_value, :integer
    remove_column :items, :buffer_kind, :string
    remove_column :items, :buffer_value, :integer
  end
end
