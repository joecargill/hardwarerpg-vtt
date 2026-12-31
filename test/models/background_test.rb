require "test_helper"

class BackgroundTest < ActiveSupport::TestCase
  test "loads predefined backgrounds with unique keys, descriptions, and valid starting_items structure" do
    backgrounds = Background.all

    assert_equal %w[ corpo street_kid nomad ], Background.keys
    assert_equal [ "Corpo", "Street Kid", "Nomad" ], backgrounds.map(&:name)
    assert_equal backgrounds.size, backgrounds.map(&:key).uniq.size

    backgrounds.each do |background|
      assert_predicate background.description, :present?
      assert_predicate background.starting_items, :frozen?
      assert_kind_of Array, background.starting_items

      background.starting_items.each do |entry|
        catalog_key = entry.is_a?(Hash) ? entry["catalog_key"] : entry
        assert_not_nil CatalogItem.find(catalog_key), "Expected #{catalog_key} in #{background.key} to match a CatalogItem"
      end
    end
  end

  test "find, find!, select_options, descriptions_by_key, and to_form_payload expose catalog data" do
    corpo = Background.find("corpo")
    assert_equal "Corpo", corpo.name
    assert_equal corpo, Background.find(:corpo)
    assert_nil Background.find("unknown")

    assert_equal corpo, Background.find!("corpo")
    assert_raises(KeyError) { Background.find!("unknown") }

    assert_equal [
      [ "Corpo", "corpo" ],
      [ "Street Kid", "street_kid" ],
      [ "Nomad", "nomad" ]
    ], Background.select_options

    descriptions = Background.descriptions_by_key
    assert_equal %w[ corpo street_kid nomad ], descriptions.keys
    assert_equal corpo.description, descriptions["corpo"]

    payload = corpo.to_form_payload
    assert_equal "corpo", payload[:key]
    assert_equal "Corpo", payload[:name]
    assert_equal corpo.description, payload[:description]
    assert_equal [], payload[:starting_items]
  end

  test "starting_catalog_items resolves string and hash starting_items entries" do
    background = Background.new(
      key: "test_bg",
      name: "Test",
      description: "Test description.",
      starting_items: [ "medkit", { "catalog_key" => "combat-knife" } ]
    )

    assert_equal [ "Medkit", "Combat Knife" ], background.starting_catalog_items.map(&:name)
  end
end
