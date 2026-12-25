class AddAttributeModifiersAndCyberwareCtlCostToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :body_modifier_kind, :string
    add_column :items, :body_modifier_value, :integer
    add_column :items, :agility_modifier_kind, :string
    add_column :items, :agility_modifier_value, :integer
    add_column :items, :control_modifier_kind, :string
    add_column :items, :control_modifier_value, :integer
    add_column :items, :cyberware_ctl_cost, :integer

    reversible do |dir|
      dir.up do
        execute <<~SQL.squish
          UPDATE items
          SET cyberware_ctl_cost = 1
          WHERE item_category = 'cyberware' AND cyberware_ctl_cost IS NULL
        SQL
      end
    end
  end
end
