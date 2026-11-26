require "test_helper"

class CatalogItemTest < ActiveSupport::TestCase
  test "loads all four catalog YAML files with unique keys" do
    items = CatalogItem.all
    assert items.any?
    assert_equal CatalogItem::SOURCES, items.map(&:source).uniq
    assert_equal items.size, items.map(&:key).uniq.size
  end

  test "every catalog item builds a valid Item for a character pack" do
    pack = characters(:bram).pack
    slot = pack.first_available_slot(size: 1)

    CatalogItem.all.each do |entry|
      item = pack.items.build(
        party: pack.party,
        name: entry.name,
        description: entry.description,
        item_category: entry.item_category,
        cyberware_subtypes: entry.cyberware_subtypes,
        die_sides: entry.die_sides,
        dual_wield: entry.dual_wield,
        trigger_die_sides: entry.trigger_die_sides,
        trigger_effect: entry.trigger_effect,
        protection_type: entry.protection_type,
        protection_option: entry.protection_option,
        uses_max: entry.uses_max,
        bulky: entry.bulky,
        petty: entry.petty,
        slot_position: entry.petty ? nil : slot,
        tag_names: entry.petty ? [] : entry.tag_names
      )

      assert item.valid?, "CatalogItem #{entry.key} failed validation: #{item.errors.full_messages.join(', ')}"
    end
  end

  test "every cyberware catalog item builds a valid Item for Installed Cyberware" do
    cyberware_container = characters(:bram).installed_cyberware

    CatalogItem.all.select { |entry| entry.item_category == "cyberware" }.each do |entry|
      item = cyberware_container.items.build(
        party: cyberware_container.party,
        name: entry.name,
        description: entry.description,
        item_category: entry.item_category,
        cyberware_subtypes: entry.cyberware_subtypes,
        die_sides: entry.die_sides,
        dual_wield: entry.dual_wield,
        trigger_die_sides: entry.trigger_die_sides,
        trigger_effect: entry.trigger_effect,
        protection_type: entry.protection_type,
        protection_option: entry.protection_option,
        slot_position: 0,
        tag_names: entry.tag_names
      )

      assert item.valid?, "Cyberware CatalogItem #{entry.key} failed validation: #{item.errors.full_messages.join(', ')}"
    end
  end

  test "grouped and to_form_payload expose catalog structure for the UI" do
    grouped = CatalogItem.grouped
    assert grouped.key?("Armory — Rifles")
    assert grouped.key?("Equipment")
    assert grouped.key?("Cyberware — Protection")
    assert grouped.key?("Hacks")

    kuang = CatalogItem.find("kuang-x20-assault-rifle")
    assert_not_nil kuang
    payload = kuang.to_form_payload
    assert_equal "Kuang X.20 Assault Rifle", payload[:name]
    assert_equal "Armory — Rifles", payload[:group_label]
    assert_equal "d8 · bulky · autofire", payload[:traits_summary]
    assert_equal "weapon", payload[:item_category]
    assert_equal 8, payload[:die_sides]
    assert_equal true, payload[:bulky]
    assert_equal [ "autofire" ], payload[:tag_names]

    cyber_payloads = CatalogItem.form_payloads(cyberware_only: true)
    assert cyber_payloads.any?
    assert cyber_payloads.all? { |entry| entry[:item_category] == "cyberware" }

    molly = CatalogItem.find("molly-razors")
    assert_equal true, molly.dual_wield
    assert_equal "d4+d4 · concealed · piercing", molly.traits_summary
    assert_equal true, molly.to_form_payload[:dual_wield]

    barrier = CatalogItem.find("kinetic-barrier")
    assert_equal %w[ protection trigger ], barrier.cyberware_subtypes
    assert_equal 4, barrier.trigger_die_sides
    assert_equal "Increase to +2 Armor until your next turn.", barrier.trigger_effect
    assert_equal "Trigger d4 · +1 Armor", barrier.traits_summary

    assert_equal CatalogItem.all.size, CatalogItem.form_payloads.size
  end
end
