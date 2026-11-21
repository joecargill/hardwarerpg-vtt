class AddTraitsAndTagsToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :armor_kind, :string
    add_column :items, :armor_value, :integer
    add_column :items, :die_sides, :integer
    add_column :items, :uses, :integer
    add_column :items, :uses_max, :integer

    create_table :item_tags do |t|
      t.references :item, null: false, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.timestamps
    end

    add_index :item_tags, %i[ item_id name ], unique: true
  end
end
