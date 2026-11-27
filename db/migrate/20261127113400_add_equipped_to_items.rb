class AddEquippedToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :equipped, :boolean, default: false, null: false
  end
end
