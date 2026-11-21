class CreatePartyInvites < ActiveRecord::Migration[8.1]
  def change
    create_table :party_invites do |t|
      t.references :party, null: false, foreign_key: true
      t.references :created_by, null: false, foreign_key: { to_table: :users }
      t.string :token, null: false
      t.datetime :revoked_at

      t.timestamps
    end

    add_index :party_invites, :token, unique: true
    add_index :party_invites, :party_id,
              unique: true,
              where: "revoked_at IS NULL",
              name: "index_party_invites_on_active_party"
  end
end
