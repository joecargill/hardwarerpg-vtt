class CreateCharacterScars < ActiveRecord::Migration[8.1]
  def change
    create_table :character_scars do |t|
      t.references :character, null: false, foreign_key: true
      t.string :condition_kind, null: false
      t.string :condition_source, null: false
      t.string :description, null: false
      t.string :stat_gain_stat
      t.integer :stat_gain_delta

      t.timestamps
    end

    add_reference :characters, :peak_recovered_wound_scar, foreign_key: { to_table: :character_scars, on_delete: :nullify }
    add_reference :characters, :peak_recovered_strain_scar, foreign_key: { to_table: :character_scars, on_delete: :nullify }
  end
end
