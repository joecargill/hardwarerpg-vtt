class AddUniqueIndexToContainersName < ActiveRecord::Migration[8.1]
  def change
    add_index :containers,
              "party_id, owner_type, owner_id, lower(name)",
              unique: true,
              name: "index_containers_on_owner_and_lower_name"
  end
end
