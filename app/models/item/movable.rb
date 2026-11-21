module Item::Movable
  extend ActiveSupport::Concern

  def move_to!(target_container:, slot_position: nil, petty: false)
    unless target_container.party_id == party_id
      errors.add(:container, "must belong to the same party")
      raise ActiveRecord::RecordInvalid, self
    end

    is_petty = ActiveModel::Type::Boolean.new.cast(petty)

    if condition?
      if is_petty
        errors.add(:base, "#{condition_label} cannot be moved to petty items")
        raise ActiveRecord::RecordInvalid, self
      end
      unless target_container == container
        errors.add(:base, "#{condition_label} cannot be moved out of a character's inventory")
        raise ActiveRecord::RecordInvalid, self
      end
    end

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

      transaction do
        update!(
          container: target_container,
          slot_position: nil,
          petty: true,
          bulky: false,
          tag_names: [],
          trashed_at: nil
        )
      end
    end

    def move_to_slot!(target_container, slot_position)
      needed_size = bulky? ? 2 : 1
      requested_slot = slot_position.present? ? slot_position.to_i : nil

      if requested_slot.present? && (requested_slot.negative? || requested_slot >= target_container.capacity)
        errors.add(:slot_position, "is not available in #{target_container.display_label}")
        raise ActiveRecord::RecordInvalid, self
      end

      transaction do
        occupant = requested_slot.present? ? target_container.item_at(requested_slot) : nil

        if occupant == self
          update!(trashed_at: nil) if trashed?
          return true
        end

        if occupant.present?
          swap_with!(occupant, target_container, requested_slot)
        else
          place_in_open_slot!(target_container, requested_slot, needed_size)
        end
      end
    end

    def place_in_open_slot!(target_container, requested_slot, needed_size)
      unless target_container.has_space_for?(needed_size, excluding: self)
        errors.add(:base, "Not enough space in #{target_container.display_label}")
        raise ActiveRecord::RecordInvalid, self
      end

      update_columns(slot_position: nil) if container_id == target_container.id && !trashed?

      resolved_slot = if needed_size == 2
        target_container.resolve_bulky_slot!(desired_slot: requested_slot, excluding: self)
      else
        requested_slot || target_container.first_available_slot(size: 1, excluding: self)
      end

      if resolved_slot.nil?
        errors.add(:slot_position, "is not available in #{target_container.display_label}")
        raise ActiveRecord::RecordInvalid, self
      end

      update!(
        container: target_container,
        slot_position: resolved_slot,
        petty: false,
        trashed_at: nil
      )
    end

    def swap_with!(occupant, target_container, requested_slot)
      needed_size = bulky? ? 2 : 1

      if trashed?
        unless target_container.has_space_for?(needed_size)
          errors.add(:base, "That slot is occupied and #{target_container.display_label} does not have enough space")
          raise ActiveRecord::RecordInvalid, self
        end

        occupant.update_columns(slot_position: nil)
        fallback = if occupant.bulky?
          target_container.resolve_bulky_slot!(excluding: [ self, occupant ])
        else
          target_container.first_available_slot(size: 1, excluding: [ self, occupant ])
        end
        occupant.update!(slot_position: fallback)

        resolved_slot = if needed_size == 2
          target_container.resolve_bulky_slot!(desired_slot: requested_slot, excluding: self)
        else
          requested_slot
        end

        update!(
          container: target_container,
          slot_position: resolved_slot,
          petty: false,
          trashed_at: nil
        )
        return
      end

      source_container = container
      source_slot = slot_position
      source_petty = petty

      if occupant.condition? && (source_container != target_container || source_petty)
        errors.add(:base, "#{occupant.condition_label} cannot be swapped out of a character's inventory")
        raise ActiveRecord::RecordInvalid, self
      end

      # Verify both containers have enough space for the incoming item sizes
      unless target_container.has_space_for?(needed_size, excluding: [ self, occupant ])
        errors.add(:base, "Not enough space in #{target_container.display_label} to swap")
        raise ActiveRecord::RecordInvalid, self
      end

      unless source_petty || source_container.has_space_for?(occupant.slot_size, excluding: [ self, occupant ])
        errors.add(:base, "Not enough space in #{source_container.display_label} to swap with a bulky item")
        raise ActiveRecord::RecordInvalid, self
      end

      # Clear both slots temporarily to prevent partial unique index collisions
      update_columns(slot_position: nil)
      occupant.update_columns(slot_position: nil)

      # Place occupant into source container
      if source_petty
        occupant.update!(container: source_container, slot_position: nil, petty: true, bulky: false, tag_names: [])
      else
        occupant_slot = if occupant.bulky?
          source_container.resolve_bulky_slot!(desired_slot: source_slot, excluding: [ self, occupant ])
        else
          source_slot
        end
        occupant.update!(container: source_container, slot_position: occupant_slot, petty: false)
      end

      # Place self into target container
      self_slot = if needed_size == 2
        target_container.resolve_bulky_slot!(desired_slot: requested_slot, excluding: self)
      else
        requested_slot
      end

      update!(
        container: target_container,
        slot_position: self_slot,
        petty: false,
        trashed_at: nil
      )
    end
end
