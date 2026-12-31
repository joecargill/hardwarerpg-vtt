class AddBackgroundToCharacters < ActiveRecord::Migration[8.1]
  BACKGROUND_KEYS = %w[ corpo street_kid nomad ].freeze

  class MigrationCharacter < ActiveRecord::Base
    self.table_name = "characters"
  end

  def up
    add_column :characters, :background, :string
    MigrationCharacter.reset_column_information

    MigrationCharacter.find_each do |character|
      if character.background.blank?
        character.update_columns(background: BACKGROUND_KEYS.sample)
      end
    end

    change_column_null :characters, :background, false
  end

  def down
    remove_column :characters, :background
  end
end
