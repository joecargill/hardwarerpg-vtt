module Item::Trashable
  extend ActiveSupport::Concern

  included do
    scope :active, -> { where(trashed_at: nil) }
    scope :trashed, -> { where.not(trashed_at: nil) }
  end

  def trashed?
    trashed_at.present?
  end

  def active?
    !trashed?
  end

  def trash!
    update!(trashed_at: Time.current, slot_position: nil)
  end

  def restore!
    return true if active?

    if petty? && container.supports_petty?
      update!(trashed_at: nil, slot_position: nil)
    elsif (open_slot = container.first_available_slot)
      update!(trashed_at: nil, slot_position: open_slot, petty: false)
    elsif (fallback_container = party.all_containers.order(:id).detect { |c| !c.full? })
      update!(
        container: fallback_container,
        trashed_at: nil,
        slot_position: fallback_container.first_available_slot,
        petty: false
      )
    else
      errors.add(:base, "No empty slots available in any container to restore this item.")
      raise ActiveRecord::RecordInvalid, self
    end
  end
end
