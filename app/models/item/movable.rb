module Item::Movable
  extend ActiveSupport::Concern

  def move_to!(target_container:, slot_position: nil, petty: false)
    unless target_container.party_id == party_id
      errors.add(:container, "must belong to the same party")
      raise ActiveRecord::RecordInvalid, self
    end

    is_petty = ActiveModel::Type::Boolean.new.cast(petty)

    if is_petty
      move_to_petty!(target_container)
    else
      move_to_slot!(target_container, slot_position)
    end
  end

  private
    def move_to_petty!(target_container)
      unless target_container.supports_petty?
        errors.add(:petty, "items can only be placed in a character's petty area")
        raise ActiveRecord::RecordInvalid, self
      end

      update!(
        container: target_container,
        slot_position: nil,
        petty: true,
        trashed_at: nil
      )
    end

    def move_to_slot!(target_container, slot_position)
      target_slot = slot_position.present? ? slot_position.to_i : target_container.first_available_slot

      if target_slot.nil? || target_slot.negative? || target_slot >= target_container.capacity
        errors.add(:slot_position, "is not available in #{target_container.display_label}")
        raise ActiveRecord::RecordInvalid, self
      end

      transaction do
        occupant = target_container.items.active.find_by(slot_position: target_slot)

        if occupant == self
          update!(trashed_at: nil) if trashed?
          return true
        end

        if occupant.present?
          swap_with!(occupant, target_container, target_slot)
        else
          update!(
            container: target_container,
            slot_position: target_slot,
            petty: false,
            trashed_at: nil
          )
        end
      end
    end

    def swap_with!(occupant, target_container, target_slot)
      if trashed?
        fallback = target_container.first_available_slot
        if fallback.nil?
          errors.add(:slot_position, "is occupied and #{target_container.display_label} is full")
          raise ActiveRecord::RecordInvalid, self
        end

        occupant.update!(slot_position: fallback)
        update!(
          container: target_container,
          slot_position: target_slot,
          petty: false,
          trashed_at: nil
        )
      else
        source_container = container
        source_slot = slot_position
        source_petty = petty

        # Temporarily clear our slot so the partial unique index allows swapping
        update_columns(slot_position: nil)

        occupant.update!(
          container: source_container,
          slot_position: source_petty ? nil : source_slot,
          petty: source_petty
        )

        update!(
          container: target_container,
          slot_position: target_slot,
          petty: false,
          trashed_at: nil
        )
      end
    end
end
