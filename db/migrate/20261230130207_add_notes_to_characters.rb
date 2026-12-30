class AddNotesToCharacters < ActiveRecord::Migration[8.1]
  def change
    add_column :characters, :notes, :text
  end
end
