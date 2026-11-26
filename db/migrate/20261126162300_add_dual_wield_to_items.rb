class AddDualWieldToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :dual_wield, :boolean, default: false, null: false
  end
end
