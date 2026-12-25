require "test_helper"

class CatalogItemTest < ActiveSupport::TestCase
  test "loads all catalog YAML files with unique keys" do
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
        armor_option: entry.armor_option,
        buffer_option: entry.buffer_option,
        body_modifier_option: entry.body_modifier_option,
        agility_modifier_option: entry.agility_modifier_option,
        control_modifier_option: entry.control_modifier_option,
        cyberware_ctl_cost: entry.cyberware_ctl_cost,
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
        armor_option: entry.armor_option,
        buffer_option: entry.buffer_option,
        body_modifier_option: entry.body_modifier_option,
        agility_modifier_option: entry.agility_modifier_option,
        control_modifier_option: entry.control_modifier_option,
        cyberware_ctl_cost: entry.cyberware_ctl_cost,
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
    assert grouped.key?("Prototypes")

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

  test "catalog definitions stay synced with marketplace v0.3" do
    # Non-bulky protection & cyberdecks
    assert_equal false, CatalogItem.find("kevlar-vest").bulky
    assert_equal false, CatalogItem.find("kuang-mk1-cyberdeck").bulky
    assert_equal false, CatalogItem.find("onosen-viii-cyberdeck").bulky
    assert_includes CatalogItem.find("combat-jacket").description, "Passes as normal clothing."

    netsuit = CatalogItem.find("onizuka-deepdive-netsuit")
    assert_equal "protection", netsuit.item_category
    assert_equal "1", netsuit.armor_option
    assert_equal "1", netsuit.buffer_option
    assert_equal "1 Armor · 1 Buffer", netsuit.traits_summary
    assert_equal 20000, netsuit.price

    bram = characters(:bram)
    netsuit_item = bram.pack.add_catalog_item!("onizuka-deepdive-netsuit", slot_position: 0, equipped: true)
    assert netsuit_item.armor?
    assert netsuit_item.buffer?
    assert_equal 1, bram.armor
    assert_equal 1, bram.buffer

    # Armory stats, tags, prices, and merged Smart weapons
    assert_equal 4, CatalogItem.find("brass-knuckles").die_sides
    assert_equal %w[ loud ], CatalogItem.find("kuang-ma35-hand-cannon").tag_names

    vector = CatalogItem.find("aegis-vector-smart-pistol")
    assert_equal "Handguns", vector.group
    assert_equal 6, vector.die_sides
    assert_equal %w[ smart ], vector.tag_names

    surge = CatalogItem.find("aegis-surge-smart-smg")
    assert_equal "Handguns", surge.group
    assert_equal %w[ blast smart ], surge.tag_names

    fractal = CatalogItem.find("aegis-fractal-smart-rifle")
    assert_equal "Rifles", fractal.group
    assert_equal 8, fractal.die_sides
    assert_equal %w[ autofire smart ], fractal.tag_names

    buckshot = CatalogItem.find("sw-buckshot-double-barrel-shotgun")
    assert_equal 8, buckshot.die_sides
    assert_equal 300, buckshot.price

    assert_equal 2500, CatalogItem.find("deftech-g1-launcher").price
    assert_equal 100, CatalogItem.find("frag-grenade").price
    assert_equal 10, CatalogItem.find("flashbang-grenade").price
    assert_equal 10, CatalogItem.find("smoke-grenade").price

    bullseye = CatalogItem.find("sw-bullseye-compound-bow")
    assert_equal 8, bullseye.die_sides
    assert_equal 1000, bullseye.price

    ghost = CatalogItem.find("onizuka-ghost-crossbow-sniper")
    assert_equal 10, ghost.die_sides
    assert_equal %w[ precise quiet retro ], ghost.tag_names
    assert_equal 1500, ghost.price

    assert_equal 75, CatalogItem.find("rifle-ammo").price
    assert_equal 100, CatalogItem.find("explosive-ammo").price
    assert_nil CatalogItem.find("smart-ammo")

    # Ammo mods (x3 uses, 3x price)
    %w[
      explosive-mod armor-piercing-mod shredder-mod incendiary-mod
      rubber-mod injector-mod emp-mod tracer-mod
    ].each do |key|
      mod = CatalogItem.find(key)
      assert_equal 3, mod.uses_max, "Expected #{key} to have uses_max 3"
      assert_includes mod.description, "One use is consumed per attack."
    end
    assert_equal 450, CatalogItem.find("explosive-mod").price
    assert_equal 750, CatalogItem.find("emp-mod").price

    # Equipment
    assert_nil CatalogItem.find("magnesium-strip")
    strips = CatalogItem.find("magnesium-strips")
    assert_equal "Magnesium Strips", strips.name
    assert_equal 3, strips.uses_max
    assert_equal true, strips.petty

    # Cyberware
    assert_equal 12000, CatalogItem.find("subdermal-armor").price
    assert_equal 10000, CatalogItem.find("neural-implant").price
    assert_equal 8000, CatalogItem.find("monowire").price
    assert_equal %w[ concealed ], CatalogItem.find("arm-blades").tag_names
    rebreather = CatalogItem.find("rebreather-maw")
    assert_equal "cyberware", rebreather.item_category
    assert_equal [], rebreather.cyberware_subtypes
    assert_equal 1000, rebreather.price

    # Hacks
    assert_nil CatalogItem.find("telemetry")
    telemeter = CatalogItem.find("telemeter")
    assert_equal "Telemeter", telemeter.name
    assert_equal 4, telemeter.die_sides
    assert_equal 1500, telemeter.price

    # Prototypes
    assert_equal "gear", CatalogItem.find("flatline-engram").item_category
    exp_speed = CatalogItem.find("experimental-speedware")
    assert_equal "cyberware", exp_speed.item_category
    assert_equal %w[ trigger ], exp_speed.cyberware_subtypes
    assert_equal 8, exp_speed.trigger_die_sides
    assert_equal "cyberware", CatalogItem.find("chrome-compressor").item_category
    assert_equal "cyberware", CatalogItem.find("personality-cloak").item_category

    # Descriptions
    CatalogItem.all.each do |entry|
      assert entry.description.present?, "Expected CatalogItem #{entry.key} to have a description"
    end

    assert_equal "Allows use of smart weapons.", CatalogItem.find("smartlink").description
    active_camo = CatalogItem.find("active-camo")
    assert_equal "Retain effect while moving.", active_camo.trigger_effect
    assert_includes active_camo.description, "Disabled after attacking or receiving damage."
  end

  test "catalog YAML files use armor_option/buffer_option without legacy protection keys" do
    CatalogItem::SOURCES.each do |source|
      path = Rails.root.join("config/catalog/#{source}.yml")
      entries = YAML.safe_load_file(path) || []

      entries.each do |attrs|
        assert_not attrs.key?("protection_type"), "Legacy protection_type in #{source}.yml (#{attrs['key']})"
        assert_not attrs.key?("protection_option"), "Legacy protection_option in #{source}.yml (#{attrs['key']})"

        if attrs["item_category"] == "protection" || Array(attrs["cyberware_subtypes"]).include?("protection")
          assert attrs["armor_option"].present? || attrs["buffer_option"].present?,
                 "Protection catalog item #{attrs['key']} must define armor_option and/or buffer_option"
        end
      end
    end
  end
end
