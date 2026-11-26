class AddDemoToUsersAndParties < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :demo, :boolean, default: false, null: false
    add_column :parties, :demo, :boolean, default: false, null: false
  end
end
