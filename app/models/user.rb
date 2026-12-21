class User < ApplicationRecord
  THEMES = %w[ system light dark ].freeze
  EXPLICIT_THEMES = %w[ light dark ].freeze

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :party_memberships, dependent: :destroy
  has_many :parties, through: :party_memberships
  has_many :characters, dependent: :nullify
  has_many :created_party_invites, class_name: "PartyInvite", foreign_key: :created_by_id, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :name, with: ->(n) { n.strip.presence }
  normalizes :theme, with: ->(t) { t.strip.downcase }

  validates :email_address, presence: true,
                            uniqueness: { case_sensitive: false },
                            format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :name, length: { maximum: 80 }, allow_nil: true
  validates :theme, inclusion: { in: THEMES }
  validates :password, length: { minimum: 8 }, if: -> { password.present? }

  after_commit :touch_parties, on: :update, if: :saved_change_to_name?

  def display_name
    name.presence || email_address
  end

  def color_scheme_meta_content
    EXPLICIT_THEMES.include?(theme) ? theme : "light dark"
  end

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

  private
    def touch_parties
      parties.find_each(&:touch)
    end
end
