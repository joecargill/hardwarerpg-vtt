class CreateCharacterTraits < ActiveRecord::Migration[8.1]
  def change
    create_table :character_traits do |t|
      t.references :character, null: false, foreign_key: true
      t.string :label, null: false
      t.string :value, null: false
      t.integer :position, null: false, default: 0

      t.timestamps
    end
  end
end
