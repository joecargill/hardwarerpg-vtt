class AllowNullContainerOnTrashedItems < ActiveRecord::Migration[8.1]
  def change
    change_column_null :items, :container_id, true
    add_column :items, :trashed_from_label, :string
    remove_foreign_key :items, :containers
    add_foreign_key :items, :containers, on_delete: :nullify
  end
end
