class CreatePartyMemberships < ActiveRecord::Migration[8.1]
  def change
    create_table :party_memberships do |t|
      t.references :party, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :role, null: false, default: "player"

      t.timestamps
    end

    add_index :party_memberships, [ :party_id, :user_id ], unique: true
  end
end
