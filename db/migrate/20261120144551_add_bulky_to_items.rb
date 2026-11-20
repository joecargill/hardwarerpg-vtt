class AddBulkyToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :bulky, :boolean, null: false, default: false
  end
end
