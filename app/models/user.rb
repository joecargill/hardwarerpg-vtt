class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :party_memberships, dependent: :destroy
  has_many :parties, through: :party_memberships
  has_many :characters, dependent: :nullify
  has_many :created_party_invites, class_name: "PartyInvite", foreign_key: :created_by_id, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :email_address, presence: true,
                            uniqueness: { case_sensitive: false },
                            format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, if: -> { password.present? }

  def player_characters
    Character.joins(party: :party_memberships)
             .where(user_id: id, party_memberships: { user_id: id, role: PartyMembership.roles[:player] })
  end

  def accessible_characters
    Character.where(party_id: party_memberships.select(:party_id))
  end

  def accessible_containers
    Container.where(party_id: party_memberships.select(:party_id))
  end

  def accessible_items
    Item.where(party_id: party_memberships.select(:party_id))
  end
end
