require "test_helper"
require Rails.root.join("db/migrate/20261231124600_add_background_to_characters")

class AddBackgroundToCharactersMigrationTest < ActiveSupport::TestCase
  test "up backfills existing characters with valid backgrounds and enforces NOT NULL" do
    migration = AddBackgroundToCharacters.new
    bram = characters(:bram)

    migration.suppress_messages do
      migration.down
      Character.reset_column_information
      assert_not Character.column_names.include?("background")

      migration.up
      Character.reset_column_information
    end

    bram.reload
    assert_includes Background.keys, bram.background
    assert_not Character.columns_hash.fetch("background").null
  ensure
    unless Character.column_names.include?("background")
      migration.suppress_messages { migration.up }
    end
    Character.reset_column_information
  end
end
