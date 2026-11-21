class Character < ApplicationRecord
  include GoldHolder
  include Character::Stats

  belongs_to :party, touch: true
  belongs_to :user, optional: true
  has_one :pack, as: :owner, class_name: "Container", dependent: :destroy

  scope :unassigned, -> { where(user_id: nil) }

  validates :name, presence: true
  validate :user_must_be_party_player, if: -> { user_id.present? }

  after_create :create_default_pack!

  delegate :slotted_items, :petty_items, :slots, :occupied_slot_count, :capacity, to: :pack

  def unassigned?
    user_id.nil?
  end

  def assigned_to?(other_user)
    user_id.present? && user_id == other_user&.id
  end

  def adopt_by!(adopting_user)
    with_lock do
      if user_id.present?
        errors.add(:base, "Character is already assigned to a player")
        raise ActiveRecord::RecordInvalid, self
      end

      unless party.player?(adopting_user)
        errors.add(:user, "must be a player in this party")
        raise ActiveRecord::RecordInvalid, self
      end

      update!(user: adopting_user)
    end
  end

  def unassign!
    update!(user: nil)
  end

  def add_condition!(kind, value: 1)
    pack.add_condition!(kind, value: value)
  end

  def update_condition!(item_id, value:)
    pack.items.active.conditions.find(item_id).update_condition_value!(value)
  end

  def remove_condition!(item_id)
    pack.items.active.conditions.find(item_id).destroy!
  end

  private
    def user_must_be_party_player
      unless party&.player?(user)
        errors.add(:user, "must be a player in this party")
      end
    end

    def create_default_pack!
      create_pack!(
        party: party,
        name: "Pack",
        capacity: Container::CHARACTER_PACK_CAPACITY,
        kind: "pack"
      )
    end
end
