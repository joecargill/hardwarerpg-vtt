class AddStatsToCharactersAndFatigueToItems < ActiveRecord::Migration[8.1]
  def change
    change_table :characters, bulk: true do |t|
      t.integer :strength, null: false, default: 10
      t.integer :strength_max, null: false, default: 10
      t.integer :dexterity, null: false, default: 10
      t.integer :dexterity_max, null: false, default: 10
      t.integer :willpower, null: false, default: 10
      t.integer :willpower_max, null: false, default: 10
      t.integer :hp, null: false, default: 4
      t.integer :hp_max, null: false, default: 4
    end

    add_column :items, :fatigue, :boolean, null: false, default: false
  end
end
