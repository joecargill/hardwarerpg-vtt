class PartyInvite < ApplicationRecord
  belongs_to :party, touch: true
  belongs_to :created_by, class_name: "User"

  has_secure_token :token

  scope :active, -> { where(revoked_at: nil) }

  def active?
    revoked_at.nil?
  end

  def revoked?
    revoked_at.present?
  end

  def revoke!
    update!(revoked_at: Time.current) unless revoked?
  end

  def accept!(user)
    if revoked?
      errors.add(:base, "This invite link has been revoked")
      raise ActiveRecord::RecordInvalid, self
    end

    party.with_lock do
      return party.membership_for(user) if party.member?(user)

      party.party_memberships.create!(user: user, role: :player)
    end
  rescue ActiveRecord::RecordNotUnique
    party.party_memberships.find_by!(user: user)
  end
end
