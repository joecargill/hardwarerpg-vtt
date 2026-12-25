class AddCyberwareCosmeticToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :cyberware_cosmetic, :boolean, default: false, null: false
  end
end
