class CreateInventorySchema < ActiveRecord::Migration[8.1]
  def change
    create_table :parties do |t|
      t.string :name, null: false
      t.integer :gold, null: false, default: 0

      t.timestamps
    end

    create_table :characters do |t|
      t.references :party, null: false, foreign_key: true
      t.string :name, null: false
      t.integer :gold, null: false, default: 0

      t.timestamps
    end

    create_table :containers do |t|
      t.references :party, null: false, foreign_key: true
      t.references :owner, polymorphic: true, null: false
      t.string :name, null: false
      t.integer :capacity, null: false, default: 10
      t.string :kind, null: false, default: "custom"
      t.integer :position, null: false, default: 0

      t.timestamps
    end

    create_table :items do |t|
      t.references :party, null: false, foreign_key: true
      t.references :container, null: false, foreign_key: true
      t.string :name, null: false
      t.integer :slot_position
      t.boolean :petty, null: false, default: false
      t.datetime :trashed_at
      t.integer :lock_version, null: false, default: 0

      t.timestamps
    end

    add_index :items, [ :container_id, :slot_position ],
              unique: true,
              where: "trashed_at IS NULL AND slot_position IS NOT NULL",
              name: "index_items_on_active_container_slot"
  end
end
