class ReplaceFatigueWithConditionsOnItems < ActiveRecord::Migration[8.1]
  def up
    add_column :items, :condition_kind, :string
    add_column :items, :condition_value, :integer

    execute "UPDATE items SET condition_kind = 'wound', condition_value = 1, name = 'Wound' WHERE fatigue = 1"

    remove_column :items, :fatigue
  end

  def down
    add_column :items, :fatigue, :boolean, null: false, default: false

    execute "UPDATE items SET fatigue = 1, name = 'Fatigue' WHERE condition_kind IS NOT NULL"

    remove_column :items, :condition_value
    remove_column :items, :condition_kind
  end
end
