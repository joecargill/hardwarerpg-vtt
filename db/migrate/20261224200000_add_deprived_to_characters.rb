class AddDeprivedToCharacters < ActiveRecord::Migration[8.1]
  def change
    add_column :characters, :deprived, :boolean, null: false, default: false
  end
end
