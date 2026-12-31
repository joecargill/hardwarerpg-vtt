class AddValuesToCharacterBonds < ActiveRecord::Migration[8.1]
  class MigrationCharacter < ActiveRecord::Base
    self.table_name = "characters"
  end

  class MigrationContainer < ActiveRecord::Base
    self.table_name = "containers"
  end

  class MigrationItem < ActiveRecord::Base
    self.table_name = "items"
  end

  class MigrationCharacterBond < ActiveRecord::Base
    self.table_name = "character_bonds"
  end

  def up
    add_column :character_bonds, :value, :integer
    add_column :character_bonds, :value_max, :integer
    MigrationCharacterBond.reset_column_information

    MigrationCharacterBond.select(:character_id).distinct.pluck(:character_id).each do |character_id|
      max_ctl = effective_max_control_for(character_id)
      MigrationCharacterBond.where(character_id: character_id).update_all(
        value: max_ctl,
        value_max: max_ctl
      )
    end

    change_column_null :character_bonds, :value, false
    change_column_null :character_bonds, :value_max, false
  end

  def down
    remove_column :character_bonds, :value
    remove_column :character_bonds, :value_max
  end

  private
    def effective_max_control_for(character_id)
      character = MigrationCharacter.find_by(id: character_id)
      return 0 if character.nil?

      cyberware_container_ids = MigrationContainer.where(
        owner_type: "Character",
        owner_id: character_id,
        kind: "cyberware"
      ).pluck(:id)

      installed_items = if cyberware_container_ids.any?
        MigrationItem.where(container_id: cyberware_container_ids, trashed_at: nil).to_a
      else
        []
      end

      set_values = []
      delta_sum = 0
      raw_ctl_cost = 0

      installed_items.each do |item|
        if item.control_modifier_kind == "set" && item.control_modifier_value.present?
          set_values << item.control_modifier_value
        elsif item.control_modifier_kind == "delta" && item.control_modifier_value.present?
          delta_sum += item.control_modifier_value
        end

        next unless item.item_category == "cyberware"

        item_cost = if !item.cyberware_ctl_cost.nil?
          item.cyberware_ctl_cost
        elsif item.cyberware_cosmetic
          0
        else
          1
        end
        raw_ctl_cost += item_cost
      end

      ceiling = ([ character.control_max ] + set_values).max + delta_sum
      ceiling -= [ raw_ctl_cost, 0 ].max
      [ ceiling, 0 ].max
    end
end
