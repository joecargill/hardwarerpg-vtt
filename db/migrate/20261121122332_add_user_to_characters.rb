class AddUserToCharacters < ActiveRecord::Migration[8.1]
  def change
    add_reference :characters, :user, null: true, foreign_key: { on_delete: :nullify }
  end
end
