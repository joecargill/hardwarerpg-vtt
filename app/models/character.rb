class Character < ApplicationRecord
  include GoldHolder
  include Character::Stats
  include Character::Traits
  include Character::Recovery
  include Character::Deprivation

  MAX_NOTES_LENGTH = 10_000

  belongs_to :party, touch: true, inverse_of: :characters
  belongs_to :user, optional: true
  has_one :pack, -> { where(kind: "pack") }, as: :owner, class_name: "Container", dependent: :destroy, inverse_of: :owner
  has_one :installed_cyberware, -> { where(kind: "cyberware") }, as: :owner, class_name: "Container", dependent: :destroy, inverse_of: :owner
  has_many :scars, -> { order(:created_at, :id) }, class_name: "CharacterScar", dependent: :destroy, inverse_of: :character
  belongs_to :peak_recovered_wound_scar, class_name: "CharacterScar", optional: true
  belongs_to :peak_recovered_strain_scar, class_name: "CharacterScar", optional: true

  scope :unassigned, -> { where(user_id: nil) }

  normalizes :name, with: ->(value) { value.to_s.strip }
  normalizes :background, with: ->(value) { value.to_s.strip.downcase.presence }

  validates :name, presence: true, length: { maximum: 120 }
  validates :background, presence: true, inclusion: { in: ->(_) { Background.keys }, allow_blank: true }
  validates :notes, length: { maximum: MAX_NOTES_LENGTH }, allow_nil: true
  validate :user_must_be_party_player, if: -> { user_id.present? }

  after_create :create_default_containers!

  delegate :slotted_items, :petty_items, :slots, :occupied_slot_count, :capacity, to: :pack

  def self.roll_background
    Background.keys.sample
  end

  def background_record
    Background.find(background)
  end

  def background_name
    background_record&.name
  end

  def background_description
    background_record&.description
  end

  def unassigned?
    user_id.nil?
  end

  def assigned_to?(other_user)
    user_id.present? && user_id == other_user&.id
  end

  def manageable_by?(other_user)
    return false if other_user.nil?

    party.game_master?(other_user) || assigned_to?(other_user)
  end
  alias_method :cyberware_manageable_by?, :manageable_by?

  def installable_cyberware_sources
    sources = []

    if pack.present?
      pack_cyberware = pack.slotted_items.select(&:cyberware?)
      sources << [ pack.display_label, pack_cyberware ] if pack_cyberware.any?
    end

    party.containers.sort_by { |c| c.name.downcase }.each do |container|
      container_cyberware = container.slotted_items.select(&:cyberware?)
      sources << [ container.display_label, container_cyberware ] if container_cyberware.any?
    end

    sources
  end

  def install_cyberware!(items)
    items = Array(items)
    return if items.empty?

    unless can_install_cyberware_items?(items)
      remaining_ctl = max_stat("control")
      invalid = items.first
      message = if remaining_ctl <= 0
        "Cannot install cyberware when Max CTL is 0"
      elsif items.all? { |item| item.effective_cyberware_ctl_cost == Item::Modifiable::DEFAULT_CYBERWARE_CTL_COST }
        "Can install at most #{remaining_ctl} more cyberware before Max CTL reaches 0"
      else
        "Not enough Max CTL to install selected cyberware (#{remaining_ctl} remaining)"
      end
      invalid.errors.add(:base, message)
      raise ActiveRecord::RecordInvalid, invalid
    end

    Item.transaction do
      # Install negative-cost (offsetting) cyberware first so high-cost implants succeed in the same batch.
      items.sort_by(&:effective_cyberware_ctl_cost).each do |item|
        item.move_to!(target_container: installed_cyberware)
        installed_cyberware.items.reset
      end
    end
  end

  def assign_to!(assigned_user)
    with_lock do
      if user_id.present?
        errors.add(:base, "Character is already assigned to a player")
        raise ActiveRecord::RecordInvalid, self
      end

      unless party.player?(assigned_user)
        errors.add(:user, "must be a player in this party")
        raise ActiveRecord::RecordInvalid, self
      end

      update!(user: assigned_user)
    end
  end

  def unassign!
    update!(user: nil)
  end

  def add_condition!(kind, value: 1, source: nil)
    pack.add_condition!(kind, value: value, source: source)
  end

  def update_condition!(item_id, source:)
    condition = pack.items.active.conditions.find(item_id)
    condition.update_condition!(source: source)
    condition
  end

  def remove_condition!(item_id)
    condition = pack.items.active.conditions.find(item_id)
    was_wound = condition.wound?

    Item.transaction do
      condition.destroy!
      if was_wound && peak_recovered_wound_severity.present? && pack.items.active.wounds.none?
        update!(peak_recovered_wound_severity: nil, peak_recovered_wound_scar: nil)
      elsif !was_wound && peak_recovered_strain_severity.present? && pack.items.active.strains.none?
        update!(peak_recovered_strain_severity: nil, peak_recovered_strain_scar: nil)
      end
    end
  end

  def fatigue_count
    return 0 if pack.nil?

    if pack.items.loaded?
      pack.items.count { |item| item.active? && item.fatigue? }
    else
      pack.items.active.fatigues.count
    end
  end

  def has_fatigue?
    fatigue_count.positive?
  end

  def add_fatigue!
    pack.add_fatigue!
  end

  def remove_fatigue!(item_id)
    pack.items.active.fatigues.find(item_id).destroy!
  end

  def rest!
    Item.transaction do
      fatigues = pack.items.active.fatigues.to_a
      fatigues.each(&:destroy!)
      party.touch if fatigues.any?
      fatigues.size
    end
  end

  private
    def user_must_be_party_player
      unless party&.player?(user)
        errors.add(:user, "must be a player in this party")
      end
    end

    def create_default_containers!
      create_pack!(
        party: party,
        name: "Pack",
        capacity: Container::CHARACTER_PACK_CAPACITY,
        kind: "pack",
        position: 0
      )
      create_installed_cyberware!(
        party: party,
        name: "Installed Cyberware",
        capacity: Container::CYBERWARE_CAPACITY,
        kind: "cyberware",
        position: 1
      )
    end
end
