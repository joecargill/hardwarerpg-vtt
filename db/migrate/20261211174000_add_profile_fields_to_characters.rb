class AddProfileFieldsToCharacters < ActiveRecord::Migration[8.1]
  def change
    change_table :characters, bulk: true do |t|
      t.integer :age
      t.string :physique
      t.string :skin
      t.string :hair
      t.string :face
      t.string :speech
      t.string :clothing
      t.string :virtue
      t.string :vice
      t.text :bond
    end
  end
end
