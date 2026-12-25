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
    return destroy! if pack_bound?

    update!(trashed_at: Time.current, slot_position: nil)
  end

  def restore!(for_user: nil)
    return true if active?

    restrict_to_manageable = for_user.present? && !party.game_master?(for_user)

    if petty? && container&.supports_petty? && (!restrict_to_manageable || container.manageable_by?(for_user))
      return update!(trashed_at: nil, trashed_from_label: nil, slot_position: nil)
    end

    needed_size = bulky? ? 2 : 1
    can_restore_to = ->(c) do
      c.accepts_item?(self) &&
        !c.cyberware_control_exhausted?(excluding: self, adding: self) &&
        c.has_space_for?(needed_size) &&
        (!restrict_to_manageable || c.manageable_by?(for_user))
    end

    target_container = if container.present? && can_restore_to.call(container)
      container
    else
      party.all_containers.order(:id).detect(&can_restore_to)
    end

    if target_container.nil?
      errors.add(:base, "No empty slots available in any container to restore this item.")
      raise ActiveRecord::RecordInvalid, self
    end

    transaction do
      resolved_slot = if bulky?
        target_container.resolve_bulky_slot!
      else
        target_container.first_available_slot(size: 1)
      end

      update!(
        container: target_container,
        trashed_at: nil,
        trashed_from_label: nil,
        slot_position: resolved_slot,
        petty: false
      )
    end
  end
end
