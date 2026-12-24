class AddFatigueToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :fatigue, :boolean, default: false, null: false
  end
end
