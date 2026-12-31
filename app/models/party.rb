class Party < ApplicationRecord
  include GoldHolder

  broadcasts_refreshes

  has_many :party_memberships, dependent: :destroy, inverse_of: :party
  has_many :users, through: :party_memberships
  has_many :party_invites, dependent: :destroy
  has_many :characters, -> { order(:created_at, :id) }, dependent: :destroy, inverse_of: :party
  has_many :containers, -> { order(:position, :id) }, as: :owner, dependent: :destroy, inverse_of: :owner
  has_many :all_containers, class_name: "Container", dependent: :destroy
  has_many :items, dependent: :destroy

  validates :name, presence: true

  def self.create_with_game_master(user:, **attributes)
    party = new(attributes)
    party.party_memberships.build(user: user, role: :game_master)
    party.save
    party
  end

  def membership_for(user)
    return nil if user.nil?

    if party_memberships.loaded?
      party_memberships.detect { |membership| membership.user_id == user.id }
    else
      party_memberships.find_by(user_id: user.id)
    end
  end

  def role_for(user)
    membership_for(user)&.role
  end

  def member?(user)
    membership_for(user).present?
  end

  def game_master?(user)
    membership_for(user)&.game_master? || false
  end

  def player?(user)
    membership_for(user)&.player? || false
  end

  def build_blank_character_for(user:)
    characters.new(
      user: assigned_character_user(user),
      body_base: nil,
      agility_base: nil,
      control_base: nil,
      stamina_max: nil,
      gold: nil,
      age: nil,
      background: nil
    )
  end

  def build_generated_character_for(user:)
    characters.new(Character.roll_profile.merge(user: assigned_character_user(user)))
  end

  def build_character_for(user:, **attributes)
    character = characters.new(Character.roll_stats.merge(user: assigned_character_user(user)))
    character.assign_profile_attributes(attributes)
    character
  end

  def active_invite
    party_invites.active.order(created_at: :desc).first
  end

  def generate_invite!(created_by:)
    raise ArgumentError, "Only the Game Master can generate party invites" unless game_master?(created_by)

    transaction do
      party_invites.active.update_all(revoked_at: Time.current, updated_at: Time.current)
      party_invites.create!(created_by: created_by)
    end
  end

  def revoke_active_invite!
    party_invites.active.update_all(revoked_at: Time.current, updated_at: Time.current)
    touch
  end

  def remove_player!(membership)
    unless membership.party_id == id && membership.player?
      raise ArgumentError, "Only player memberships in this party can be removed"
    end

    transaction do
      characters.where(user_id: membership.user_id).update_all(user_id: nil, updated_at: Time.current)
      membership.destroy!
      touch
    end
  end

  def trashed_items
    items.trashed.includes(:item_tags, container: :owner).order(trashed_at: :desc)
  end

  def empty_trash!
    transaction do
      items.trashed.destroy_all
      touch
    end
  end

  def create_container_from_preset!(kind)
    preset = Container::PRESETS.fetch(kind.to_s)
    next_position = (containers.maximum(:position) || -1) + 1
    containers.create!(
      party: self,
      name: preset[:name],
      capacity: preset[:capacity],
      kind: kind.to_s,
      position: next_position
    )
  end

  private
    def assigned_character_user(user)
      raise ArgumentError, "User is not a member of this party" unless member?(user)

      player?(user) ? user : nil
    end
end
