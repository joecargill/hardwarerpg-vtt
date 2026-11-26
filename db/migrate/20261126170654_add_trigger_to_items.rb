class AddTriggerToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :trigger_die_sides, :integer
    add_column :items, :trigger_effect, :text
  end
end
