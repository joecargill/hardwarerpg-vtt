class PartyMembership < ApplicationRecord
  belongs_to :party, touch: true, inverse_of: :party_memberships
  belongs_to :user

  enum :role, { game_master: "game_master", player: "player" }, validate: true

  validates :user_id, uniqueness: { scope: :party_id, message: "is already a member of this party" }
end
