module Item::Movable
  extend ActiveSupport::Concern

  # A container the item could be sent to from the move form. Full containers
  # are still listed so the player can see why they're unavailable.
  Destination = Data.define(:container, :status) do
    def selectable?
      status == :available
    end

    def full?
      status == :full
    end
  end

  def move_destinations(for_user: nil)
    character_scope = if trashed? && for_user.present? && !party.game_master?(for_user)
      party.characters.where(user_id: for_user.id)
    else
      party.characters
    end
    character_packs = character_scope.includes(:pack)
                                     .sort_by { |character| character.name.downcase }
                                     .filter_map(&:pack)
    party_containers = party.containers.sort_by { |container| container.name.downcase }

    (character_packs + party_containers)
      .reject { |candidate| active? && candidate.id == container_id }
      .map do |candidate|
        Destination.new(container: candidate, status: destination_status_for(candidate))
      end
  end

  def uninstall_destinations
    return [] unless installed_cyberware?

    owner_pack = container.owner.pack
    party_containers = party.containers.sort_by { |c| c.name.downcase }

    ([ owner_pack ].compact + party_containers).map do |candidate|
      Destination.new(container: candidate, status: destination_status_for(candidate))
    end
  end

  def move_to!(target_container:, slot_position: nil, petty: nil)
    unless target_container.party_id == party_id
      errors.add(:container, "must belong to the same party")
      raise ActiveRecord::RecordInvalid, self
    end

    is_petty = petty.nil? ? (slot_position.blank? && petty? && target_container.supports_petty?) : (ActiveModel::Type::Boolean.new.cast(petty) == true)

    if pack_bound? && (target_container.id != container_id || is_petty)
      errors.add(:base, "#{entry_label} can only be moved within its character's inventory")
      raise ActiveRecord::RecordInvalid, self
    end

    if target_container.character_cyberware? && !cyberware?
      errors.add(:base, "Only Cyberware items can be placed in Installed Cyberware")
      raise ActiveRecord::RecordInvalid, self
    end

    if is_petty
      move_to_petty!(target_container)
    else
      move_to_slot!(target_container, slot_position)
    end
  end

  private
    def destination_status_for(candidate)
      return :available if petty? && candidate.supports_petty?

      needed_size = bulky? && !candidate.character_cyberware? ? 2 : 1
      candidate.has_space_for?(needed_size, excluding: self) ? :available : :full
    end

    def move_to_petty!(target_container)
      unless target_container.supports_petty?
        errors.add(:petty, "items cannot be stored in #{target_container.display_label}")
        raise ActiveRecord::RecordInvalid, self
      end

      unless Item::PETTY_CATEGORIES.include?(item_category)
        errors.add(:petty, "items can only be Gear or Consumable")
        raise ActiveRecord::RecordInvalid, self
      end

      transaction do
        update!(
          container: target_container,
          slot_position: nil,
          petty: true,
          bulky: false,
          tag_names: [],
          trashed_at: nil,
          trashed_from_label: nil
        )
      end
    end

    def move_to_slot!(target_container, slot_position)
      effective_bulky = target_container.character_cyberware? ? false : bulky?
      needed_size = effective_bulky ? 2 : 1
      requested_slot = slot_position.present? ? slot_position.to_i : nil

      if requested_slot.present? && (requested_slot.negative? || requested_slot >= target_container.capacity)
        add_container_space_error(target_container, "is not available in #{target_container.display_label}", attribute: :slot_position)
        raise ActiveRecord::RecordInvalid, self
      end

      transaction do
        occupant = requested_slot.present? ? target_container.item_at(requested_slot) : nil

        if occupant == self
          update!(trashed_at: nil, trashed_from_label: nil) if trashed?
          return true
        end

        if occupant.present?
          swap_with!(occupant, target_container, requested_slot, needed_size, effective_bulky)
        else
          place_in_open_slot!(target_container, requested_slot, needed_size, effective_bulky)
        end
      end
    end

    def place_in_open_slot!(target_container, requested_slot, needed_size, effective_bulky)
      if target_container.character_cyberware? && (container_id != target_container.id || trashed?) && target_container.cyberware_control_exhausted?(excluding: self, adding: self)
        remaining_ctl = target_container.owner.max_stat("control")
        message = if remaining_ctl <= 0
          "Cannot install cyberware when Max CTL is 0"
        else
          "Not enough Max CTL to install #{name} (costs #{effective_cyberware_ctl_cost}, #{remaining_ctl} remaining)"
        end
        errors.add(:base, message)
        raise ActiveRecord::RecordInvalid, self
      end

      unless target_container.has_space_for?(needed_size, excluding: self)
        add_container_space_error(target_container, "Not enough space in #{target_container.display_label}")
        raise ActiveRecord::RecordInvalid, self
      end

      original_slot = slot_position
      cleared_slot = container_id == target_container.id && !trashed?
      update_columns(slot_position: nil) if cleared_slot

      resolved_slot = if needed_size == 2
        target_container.resolve_bulky_slot!(desired_slot: requested_slot, excluding: self)
      else
        requested_slot || target_container.first_available_slot(size: 1, excluding: self)
      end

      if resolved_slot.nil?
        add_container_space_error(target_container, "is not available in #{target_container.display_label}", attribute: :slot_position)
        raise ActiveRecord::RecordInvalid, self
      end

      update!(
        container: target_container,
        slot_position: resolved_slot,
        petty: false,
        bulky: effective_bulky,
        trashed_at: nil,
        trashed_from_label: nil
      )
    rescue ActiveRecord::RecordInvalid, ActiveRecord::StaleObjectError
      self.slot_position = original_slot if cleared_slot
      raise
    end

    def swap_with!(occupant, target_container, requested_slot, needed_size, effective_bulky)
      if occupant.pack_bound? && (container_id != target_container.id || petty? || trashed?)
        occupant_label = occupant.fatigue? ? "Fatigue" : "a #{occupant.condition_label}"
        errors.add(:base, "Cannot swap with #{occupant_label} from another container")
        raise ActiveRecord::RecordInvalid, self
      end

      if trashed?
        if target_container.character_cyberware? && target_container.cyberware_control_exhausted?(excluding: self, adding: self)
          remaining_ctl = target_container.owner.max_stat("control")
          message = if remaining_ctl <= 0
            "Cannot install cyberware when Max CTL is 0"
          else
            "Not enough Max CTL to install #{name} (costs #{effective_cyberware_ctl_cost}, #{remaining_ctl} remaining)"
          end
          errors.add(:base, message)
          raise ActiveRecord::RecordInvalid, self
        end

        unless target_container.has_space_for?(needed_size)
          add_container_space_error(target_container, "That slot is occupied and #{target_container.display_label} does not have enough space")
          raise ActiveRecord::RecordInvalid, self
        end

        occupant_original_slot = occupant.slot_position
        occupant.update_columns(slot_position: nil)
        begin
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
            bulky: effective_bulky,
            trashed_at: nil,
            trashed_from_label: nil
          )
        rescue ActiveRecord::RecordInvalid, ActiveRecord::StaleObjectError
          occupant.slot_position = occupant_original_slot
          raise
        end
        return
      end

      source_container = container
      source_slot = slot_position
      source_petty = petty

      if source_container.character_cyberware? && !occupant.cyberware?
        errors.add(:base, "Only Cyberware items can be placed in Installed Cyberware")
        raise ActiveRecord::RecordInvalid, self
      end

      if source_petty && !Item::PETTY_CATEGORIES.include?(occupant.item_category)
        errors.add(:base, "Only Gear and Consumable items can be moved into Petty items")
        raise ActiveRecord::RecordInvalid, self
      end

      unless target_container.has_space_for?(needed_size, excluding: [ self, occupant ])
        add_container_space_error(target_container, "Not enough space in #{target_container.display_label} to swap")
        raise ActiveRecord::RecordInvalid, self
      end

      unless source_petty || source_container.has_space_for?(occupant.slot_size, excluding: [ self, occupant ])
        add_container_space_error(source_container, "Not enough space in #{source_container.display_label} to swap with a bulky item")
        raise ActiveRecord::RecordInvalid, self
      end

      occupant_original_slot = occupant.slot_position
      # Clear both slots temporarily to prevent partial unique index collisions
      update_columns(slot_position: nil)
      occupant.update_columns(slot_position: nil)

      begin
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

        self_slot = if needed_size == 2
          target_container.resolve_bulky_slot!(desired_slot: requested_slot, excluding: self)
        else
          requested_slot
        end

        update!(
          container: target_container,
          slot_position: self_slot,
          petty: false,
          bulky: effective_bulky,
          trashed_at: nil,
          trashed_from_label: nil
        )
      rescue ActiveRecord::RecordInvalid, ActiveRecord::StaleObjectError
        self.slot_position = source_slot
        occupant.slot_position = occupant_original_slot
        raise
      end
    end

    def add_container_space_error(container, message, attribute: :base)
      if container.character_cyberware?
        errors.add(:base, "Could not install cyberware")
      else
        errors.add(attribute, message)
      end
    end
end
