require "test_helper"

class InventoryFlowTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as(users(:alice))
    @party = parties(:iron_lanterns)
    @bram = characters(:bram)
    @car = containers(:car)
  end

  test "viewing party inventory shows characters, containers, gold, trash, and hides remove button and installed cyberware" do
    get party_path(@party)
    assert_response :success
    assert_select "h1", "The Iron Lanterns"
    assert_select "h3", "Bram"
    assert_select "h3", "Car"
    assert_select "a[href='#{party_character_path(@party, @bram)}'], form[action='#{party_character_path(@party, @bram)}']", count: 0
    assert_select "#installed_cyberware_character_#{@bram.id}", count: 0
    assert_select "a[href='#{new_character_condition_path(@bram, kind: 'wound')}'][data-turbo-frame='item_editor_frame']", text: "+ Wound"
    assert_select "a[href='#{new_character_condition_path(@bram, kind: 'strain')}'][data-turbo-frame='item_editor_frame']", text: "+ Strain"
    assert_select "#character_#{@bram.id} header", text: /Player:\s*Alice/
    assert_select "#character_#{@bram.id} header", text: /Creds/
    assert_select "#character_#{@bram.id} header", text: /Slots/
  end

  test "adding an item to an empty slot via POST" do
    assert_difference -> { @bram.pack.items.active.count }, 1 do
      post container_items_path(@bram.pack), params: {
        item: { name: "Dagger", slot_position: 2, petty: false }
      }
    end
    assert_redirected_to party_path(@party)
    assert_equal "Dagger", @bram.pack.item_at(2).name
  end

  test "moving an item via JSON PATCH (drag and drop)" do
    item = @bram.pack.add_item!(name: "Shield", slot_position: 0)

    patch item_move_path(item),
          params: { container_id: @car.id, slot_position: 3, petty: false },
          as: :json

    assert_response :ok
    assert_equal @car, item.reload.container
    assert_equal 3, item.slot_position
  end

  test "trashing and restoring an item via RESTful trashing resource" do
    item = @bram.pack.add_item!(name: "Torch", slot_position: 1)

    post item_trashing_path(item), as: :json
    assert_response :ok
    assert item.reload.trashed?

    delete item_trashing_path(item)
    assert_redirected_to party_path(@party)
    assert item.reload.active?
  end

  test "updating character and party gold via confirmation modal" do
    get party_path(@party)
    assert_response :success
    assert_select "a[href='#{edit_character_gold_path(@bram)}'][data-turbo-frame='item_editor_frame']"
    assert_select "a[href='#{edit_party_gold_path(@party)}'][data-turbo-frame='item_editor_frame']"

    get character_path(@bram)
    assert_response :success
    assert_select "a[href='#{edit_character_gold_path(@bram)}'][data-turbo-frame='item_editor_frame']"

    get edit_character_gold_path(@bram), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "form[action='#{character_gold_path(@bram)}'][method='post']" do
        assert_select "input[type='number'][name='gold'][value='#{@bram.gold}']"
        assert_select "button[type='button'][data-action='click->item-dialog#decrementNumber']"
        assert_select "button[type='button'][data-action='click->item-dialog#incrementNumber']"
        assert_select "button[type='button']", text: "Cancel"
        assert_select "input[type='submit'][value='Save']"
      end
    end

    get edit_party_gold_path(@party), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "form[action='#{party_gold_path(@party)}'][method='post']" do
        assert_select "input[type='number'][name='gold'][value='#{@party.gold}']"
        assert_select "input[type='submit'][value='Save']"
      end
    end

    patch character_gold_path(@bram), params: { delta: 5 }
    assert_equal 30, @bram.reload.gold

    patch party_gold_path(@party), params: { gold: 350 }
    assert_equal 350, @party.reload.gold
  end

  test "creating party container from presets and custom container modal" do
    get party_path(@party)
    assert_response :success
    assert_select "a[href='#{new_party_container_path(@party)}'][data-turbo-frame='item_editor_frame']", text: "+ Custom Container"

    get new_party_container_path(@party), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "New Custom Container"
      assert_select "input[name='container[name]'][required]"
      assert_select "input[type='number'][name='container[capacity]']"
      assert_select "button[type='button'][data-action='click->item-dialog#decrementNumber']"
      assert_select "button[type='button'][data-action='click->item-dialog#incrementNumber']"
      assert_select "input[type='submit'][value='Add Container']"
    end

    assert_difference -> { @party.containers.count }, 2 do
      post party_containers_path(@party), params: { preset: "van" }
      post party_containers_path(@party), params: { container: { name: "Safehouse", capacity: 12 } }
    end

    assert_equal 10, @party.containers.find_by!(name: "Van").capacity
    assert_equal 12, @party.containers.find_by!(name: "Safehouse").capacity
  end

  test "editing an item name and bulky status via PATCH" do
    item = @bram.pack.add_item!(name: "Spear", slot_position: 9)

    patch item_path(item), params: { item: { name: "Pike", bulky: "1" } }
    assert_redirected_to party_path(@party)

    item.reload
    assert_equal "Pike", item.name
    assert item.bulky?
    assert_equal 8, item.slot_position
  end

  test "viewing standalone character sheet shows BOD/AGL/CTL/Stamina, Armor, Buffer, and Installed Cyberware" do
    get character_path(@bram)
    assert_response :success
    assert_select "h1", "Bram"
    assert_select "a[href=?]", party_path(@party)
    assert_select "#body_character_#{@bram.id}", text: /Base 14/
    assert_select "#agility_character_#{@bram.id}", text: /Base 11/
    assert_select "#control_character_#{@bram.id}", text: /Base 9/
    assert_select "#stamina_character_#{@bram.id}", text: /Cur \/ Max/
    assert_select "#armor_character_#{@bram.id}"
    assert_select "#buffer_character_#{@bram.id}"
    assert_select "#installed_cyberware_character_#{@bram.id}[data-drop-kind='cyberware']"
  end

  test "adjusting character stats via PATCH" do
    patch character_stat_path(@bram, :body), params: { delta: -1 }
    assert_redirected_to character_path(@bram)
    assert_equal 13, @bram.reload.body
  end

  test "adding, updating, and removing wound and strain via RESTful conditions resource" do
    get new_character_condition_path(@bram, kind: "wound"), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "Add Wound"
      assert_select "input[type='radio'][name='condition_source']", count: 3
      assert_select "[data-item-dialog-target='conditionPreviewEffect']"
    end

    get new_character_condition_path(@bram, kind: "strain"), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "Add Strain"
      assert_select "input[type='radio'][name='condition_source']", count: 0
      assert_select "span", text: "Stress"
    end

    assert_difference -> { @bram.pack.items.active.wounds.count }, 1 do
      post character_conditions_path(@bram), params: { kind: "wound", condition_value: 4, condition_source: "cutting" }
    end
    assert_redirected_to character_path(@bram)

    assert_difference -> { @bram.pack.items.active.strains.count }, 1 do
      post character_conditions_path(@bram), params: { kind: "strain", condition_value: 2 }
    end
    assert_redirected_to character_path(@bram)

    wound = @bram.pack.items.active.wounds.first!
    strain = @bram.pack.items.active.strains.first!
    assert_equal 4, wound.condition_value
    assert_equal "cutting", wound.condition_source
    assert_equal 9, wound.slot_position
    assert_equal 2, strain.condition_value
    assert_equal "stress", strain.condition_source
    assert_equal 8, strain.slot_position

    patch character_condition_path(@bram, strain), params: { condition_value: 11 }
    assert_redirected_to character_path(@bram)
    assert_equal 11, strain.reload.condition_value

    patch character_condition_path(@bram, strain), params: { condition_value: 25 }
    assert_redirected_to character_path(@bram)
    assert_equal 11, strain.reload.condition_value

    get character_path(@bram)
    assert_response :success
    assert_select "span.font-medium:not(.italic)", text: "Wound (4)"
    assert_select "span.font-medium:not(.italic)", text: "Strain (11)"
    assert_select "p", text: /Cutting · Heavy blood loss/

    assert_difference -> { @bram.pack.items.active.conditions.count }, -2 do
      delete character_condition_path(@bram, wound)
      delete character_condition_path(@bram, strain)
    end
    assert_redirected_to character_path(@bram)
  end

  test "conditions controller returns targeted turbo streams for party and character views" do
    post character_conditions_path(@bram),
         params: { kind: "wound", condition_value: 1, condition_source: "gunshot" },
         headers: { "HTTP_REFERER" => party_path(@party) },
         as: :turbo_stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_select "turbo-stream[action='replace'][target='character_#{@bram.id}']"
    assert_select "turbo-stream[action='replace'][target='stats_character_#{@bram.id}']", count: 0

    wound = @bram.pack.items.active.wounds.first!
    patch character_condition_path(@bram, wound),
          params: { condition_value: 7, condition_source: "crushing" },
          headers: { "HTTP_REFERER" => party_path(@party) },
          as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream[action='replace'][target='character_#{@bram.id}']"
    assert_equal 7, wound.reload.condition_value
    assert_equal "crushing", wound.condition_source

    delete character_condition_path(@bram, wound),
           headers: { "HTTP_REFERER" => party_path(@party) },
           as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream[action='replace'][target='character_#{@bram.id}']"

    9.times { |i| @bram.pack.add_item!(name: "Gear #{i}", slot_position: i) }
    post character_conditions_path(@bram),
         params: { kind: "strain" },
         headers: { "HTTP_REFERER" => character_path(@bram) },
         as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream[action='replace'][target='character_#{@bram.id}']"
    assert_select "turbo-stream[action='replace'][target='stats_character_#{@bram.id}']" do
      assert_select "#stamina_character_#{@bram.id} span.text-xl", text: "0"
    end

    strain = @bram.pack.items.active.strains.first!
    delete character_condition_path(@bram, strain),
           headers: { "HTTP_REFERER" => character_path(@bram) },
           as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream[action='replace'][target='stats_character_#{@bram.id}']" do
      assert_select "#stamina_character_#{@bram.id} span.text-xl", text: @bram.stamina.to_s
    end
  end

  test "condition modal renders auto-saving touch stepper, source selector, and ruleset effect" do
    wound = @bram.add_condition!(:wound, value: 1, source: "gunshot")

    get character_condition_path(@bram, wound), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "Wound (1)"
      assert_select "form[action='#{character_condition_path(@bram, wound)}'] button[aria-label='Delete #{wound.display_name}'] svg"
      assert_select "button[aria-label='Close']"
      assert_select "form[action='#{character_condition_path(@bram, wound)}'][data-keep-dialog-open='true']", count: 5
      assert_select "p", text: wound.condition_effect
    end

    patch character_condition_path(@bram, wound),
          params: { delta: 1 },
          headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_equal 2, wound.reload.condition_value
    assert_select "turbo-frame#item_editor_frame span.text-3xl", text: "2"

    patch character_condition_path(@bram, wound),
          params: { condition_source: "cutting" },
          headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_equal "cutting", wound.reload.condition_source

    patch character_condition_path(@bram, wound),
          params: { delta: 50 },
          headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_equal 12, wound.reload.condition_value
  end

  test "viewing party avoids N+1 container and trash queries" do
    queries = []
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      next if payload[:name] == "SCHEMA"

      queries << payload[:sql]
    end

    begin
      get party_path(@party)
      assert_response :success
    ensure
      ActiveSupport::Notifications.unsubscribe(subscriber)
    end

    assert_operator queries.size, :<=, 20, "Expected <= 20 SQL queries, got #{queries.size}:\n#{queries.join("\n")}"
  end

  test "empty slots and add petty link directly to detailed item creation modal with catalog picker" do
    get party_path(@party)
    assert_response :success
    assert_select "[data-inline-slot-target='form']", count: 0
    assert_select "a[href='#{new_container_item_path(@bram.pack, slot_position: 0, petty: false)}'][data-turbo-frame='item_editor_frame']", text: /Empty slot/
    assert_select "a[href='#{new_container_item_path(@bram.pack, petty: true)}'][data-turbo-frame='item_editor_frame']", text: "+ Add petty"

    get new_container_item_path(@bram.pack), params: { slot_position: 3, name: "Carbine" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame"
    assert_select "[data-catalog-items]" do |elements|
      payload = JSON.parse(elements.first["data-catalog-items"])
      keys = payload.map { |entry| entry["key"] }
      assert_includes keys, "kuang-x20-assault-rifle"
      assert_includes keys, "medkit"
      assert_includes keys, "subdermal-armor"
      assert_includes keys, "ping"
    end
    assert_select "input[name='item[name]'][value='Carbine'][role='combobox'][aria-controls='catalog_suggestions_listbox']"
    assert_select "input[type='radio'][name='item[item_category]']", count: 6
    assert_select "input[type='checkbox'][name='item[cyberware_subtypes][]']", count: 3
    assert_select "input[type='radio'][name='item[protection_type]']", count: 2
    assert_select "input[type='hidden'][name='item[die_sides]'][value='4']"
    assert_select "input#item_dual_wield_toggle[type='checkbox'][data-action='change->item-dialog#toggleDualWield']"
    assert_select "label[for='item_dual_wield_toggle']", text: /Dual wield/
    assert_select "input[type='hidden'][name='item[protection_option]'][value='1']"
    assert_select "input#item_protection_bonus_toggle[type='checkbox'][data-action='change->item-dialog#toggleProtectionBonus']"
    assert_select "input[type='hidden'][name='item[uses_max]'][value='1']"

    get new_container_item_path(@bram.pack), params: { petty: "1", name: "Charm" }
    assert_response :success
    assert_select "input[name='item[name]'][value='Charm']"
    assert_select "input[name='item[tag_names][]']", count: 0
  end

  test "creating, viewing, and editing protection, cyberware, hack, and consumable items via modal workflow" do
    assert_difference -> { @bram.pack.items.active.count }, 1 do
      post container_items_path(@bram.pack), params: {
        item: {
          name: "Powered Armor",
          description: "Reinforced alloy suit.",
          slot_position: 0,
          petty: false,
          bulky: "1",
          item_category: "protection",
          protection_type: "armor",
          protection_option: "2",
          tag_names: [ "", "slow" ]
        }
      }
    end
    assert_redirected_to party_path(@party)

    armor = @bram.pack.item_at(0)
    assert_equal "protection", armor.item_category
    assert_equal "armor", armor.protection_type
    assert_equal "2", armor.protection_option
    assert_equal %w[ slow ], armor.tag_names

    @bram.pack.add_item!(
      name: "Kuang MK.1 Cyberdeck",
      slot_position: 2,
      item_category: "protection",
      protection_type: "buffer",
      protection_option: "+2"
    )
    assert_equal 2, @bram.armor
    assert_equal 2, @bram.buffer

    get item_path(armor)
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "header" do
        assert_select "form[action='#{item_trashing_path(armor)}'] button[aria-label='Delete #{armor.name}'] svg"
        assert_select "a[href='#{edit_item_path(armor)}'][data-turbo-frame='item_editor_frame'][aria-label='Edit #{armor.name}'] svg"
        assert_select "button[aria-label='Close']"
      end
      assert_select "h2", text: "Powered Armor"
      assert_select "span", text: "2 Armor"
      assert_select "p", text: "Reinforced alloy suit."
    end

    get edit_item_path(armor)
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "input[type='radio'][name='item[item_category]'][value='protection'][checked]"
      assert_select "input[type='radio'][name='item[protection_type]'][value='armor'][checked]"
      assert_select "input[type='hidden'][name='item[protection_option]'][value='2']"
      assert_select "input#item_protection_bonus_toggle:not([checked])"
    end

    # Install multi-subtype Cyberware directly into Installed Cyberware
    assert_difference -> { @bram.installed_cyberware.items.active.count }, 1 do
      post container_items_path(@bram.installed_cyberware), params: {
        item: {
          name: "Kinetic Barrier",
          item_category: "cyberware",
          cyberware_subtypes: [ "", "protection", "weapon" ],
          protection_type: "armor",
          protection_option: "+1",
          die_sides: "4"
        }
      }
    end
    assert_equal 3, @bram.armor
    assert_equal 8, @bram.max_stat("control")

    # Switch category from Protection -> Hack
    patch item_path(armor), params: {
      item: {
        name: "Blackout",
        description: "EMP signal.",
        bulky: "0",
        item_category: "hack",
        die_sides: "10",
        tag_names: [ "" ]
      }
    }
    assert_redirected_to party_path(@party)
    armor.reload
    assert_equal "hack", armor.item_category
    assert_equal 10, armor.die_sides
    assert_nil armor.protection_type
    assert_equal 1, @bram.armor
  end

  test "modal create and edit return 422 inside turbo frame on validation failure" do
    post container_items_path(@bram.pack),
         params: { item: { name: "Bad Item", slot_position: 0, item_category: "consumable", uses: 5, uses_max: 2 } },
         headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "turbo-frame#item_editor_frame [role='alert']"

    item = @bram.pack.add_item!(name: "Valid Item", slot_position: 0)
    patch item_path(item),
          params: { item: { name: "Valid Item", item_category: "consumable", uses: 4, uses_max: 2 } },
          headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "turbo-frame#item_editor_frame [role='alert']"
  end

  test "adjusting item uses inside item details modal keeps item in slot at zero and clamps to max" do
    torch = @bram.pack.add_item!(name: "Torch", slot_position: 4, uses_max: 2)

    get item_path(torch)
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "form[action='#{item_uses_path(torch)}'][data-keep-dialog-open='true']", count: 2
      assert_select "span", text: "2/2 uses"
    end

    patch item_uses_path(torch),
          params: { delta: -1 },
          headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_equal 1, torch.reload.uses
    assert_select "turbo-frame#item_editor_frame span", text: "1/2 uses"

    patch item_uses_path(torch), params: { delta: -1 }
    assert_redirected_to party_path(@party)
    assert_equal 0, torch.reload.uses
    assert torch.active?
    assert_equal 4, torch.slot_position

    patch item_uses_path(torch), params: { delta: 5 }
    assert_equal 2, torch.reload.uses
  end

  test "consumables start at max uses and preserve or clamp current uses on edit" do
    post container_items_path(@bram.pack), params: {
      item: { name: "Stimpak", slot_position: 5, item_category: "consumable", uses_max: "4" }
    }
    assert_redirected_to party_path(@party)

    stimpak = @bram.pack.item_at(5)
    assert_equal 4, stimpak.uses
    assert_equal 4, stimpak.uses_max

    stimpak.adjust_uses!(-2)
    assert_equal 2, stimpak.reload.uses

    patch item_path(stimpak), params: {
      item: { name: "Military Stimpak", item_category: "consumable", uses_max: "6" }
    }
    assert_redirected_to party_path(@party)
    assert_equal "Military Stimpak", stimpak.reload.name
    assert_equal 2, stimpak.uses
    assert_equal 6, stimpak.uses_max

    patch item_path(stimpak), params: {
      item: { name: "Military Stimpak", item_category: "consumable", uses_max: "1" }
    }
    assert_redirected_to party_path(@party)
    assert_equal 1, stimpak.reload.uses
    assert_equal 1, stimpak.uses_max
  end

  test "party view hides armor total and descriptions while showing view links and item traits" do
    chainmail = @bram.pack.add_item!(
      name: "Chainmail",
      slot_position: 0,
      bulky: true,
      item_category: "protection",
      protection_type: "armor",
      protection_option: "2",
      description: "Secret party-hidden description"
    )
    carbine = @bram.pack.add_item!(
      name: "Carbine",
      slot_position: 2,
      die_sides: 8,
      tag_names: %w[ autofire precise ]
    )
    torch = @bram.pack.add_item!(name: "Torch", slot_position: 3, uses_max: 3)
    ring = @bram.pack.add_item!(name: "Ward Ring", petty: true, description: "Petty hidden note")

    get party_path(@party)
    assert_response :success
    assert_select "#card_armor_character_#{@bram.id}", count: 0
    assert_no_match "Secret party-hidden description", response.body
    assert_no_match "Petty hidden note", response.body
    assert_select "a[href='#{item_path(chainmail)}'][data-turbo-frame='item_editor_frame']"
    assert_select "a[href='#{item_path(ring)}'][data-turbo-frame='item_editor_frame']"
    assert_select "a[href='#{edit_item_path(carbine)}']", count: 0
    assert_select "a[href='#{edit_item_path(ring)}']", count: 0
    assert_select "form[action='#{item_uses_path(torch)}']", count: 0
    assert_select "span[title='Roll d8']" do
      assert_select "svg"
      assert_select "span", text: "d8"
    end
    assert_select "span", text: "3 uses"
    assert_select "span.italic", text: "autofire"
    assert_select "span.italic", text: "precise"

    get character_path(@bram)
    assert_response :success
    assert_select "#armor_character_#{@bram.id}", text: /2/
    assert_select "#buffer_character_#{@bram.id}", text: /0/

    get characters_path
    assert_response :success
    assert_select "dd", text: "2 / 3"
  end

  test "dual wield toggle creates and edits weapons with dX+dX die labels" do
    post container_items_path(@bram.pack), params: {
      item: {
        name: "Twin SMGs",
        slot_position: 0,
        item_category: "weapon",
        die_sides: "6",
        dual_wield: "1"
      }
    }
    assert_redirected_to party_path(@party)

    smgs = @bram.pack.item_at(0)
    assert smgs.dual_wield?
    assert_equal "d6+d6", smgs.die_label

    get party_path(@party)
    assert_response :success
    assert_select "span[title='Roll d6+d6'] span", text: "d6+d6"

    get item_path(smgs), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "span", text: "d6+d6"

    get edit_item_path(smgs), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "input#item_dual_wield_toggle[checked]"
    assert_select "[data-item-dialog-target='dieDisplay']", text: "d6+d6"

    patch item_path(smgs), params: {
      item: {
        name: "Single SMG",
        item_category: "weapon",
        die_sides: "8",
        dual_wield: "0"
      }
    }
    assert_redirected_to party_path(@party)
    assert_not smgs.reload.dual_wield?
    assert_equal "d8", smgs.die_label
  end

  test "item type icons replace bulky icons in pack and show subtype icons only in installed cyberware" do
    weapon = @bram.pack.add_item!(name: "Shotgun", slot_position: 0, bulky: true, item_category: "weapon", die_sides: 8)
    hack = @bram.pack.add_item!(name: "Ping", slot_position: 2, item_category: "hack", die_sides: 4)
    armor = @bram.pack.add_item!(name: "Kevlar Vest", slot_position: 3, bulky: true, item_category: "protection", protection_type: "armor", protection_option: "1")
    buffer = @bram.pack.add_item!(name: "Cyberdeck", slot_position: 5, bulky: true, item_category: "protection", protection_type: "buffer", protection_option: "+1")
    packed_cyber = @bram.pack.add_item!(
      name: "Packed Barrier",
      slot_position: 7,
      item_category: "cyberware",
      cyberware_subtypes: %w[ weapon protection ],
      die_sides: 4,
      protection_type: "armor",
      protection_option: "+1"
    )
    gear = @bram.pack.add_item!(name: "Crowbar", slot_position: 8, item_category: "gear")
    consumable = @bram.pack.add_item!(name: "Medkit", slot_position: 9, item_category: "consumable", uses_max: 3)

    installed_hybrid = @bram.installed_cyberware.add_item!(
      name: "Kinetic Barrier",
      item_category: "cyberware",
      cyberware_subtypes: %w[ weapon protection ],
      die_sides: 4,
      protection_type: "armor",
      protection_option: "+1"
    )
    installed_buffer = @bram.installed_cyberware.add_item!(
      name: "Self ICE",
      item_category: "cyberware",
      cyberware_subtypes: [ "protection" ],
      protection_type: "buffer",
      protection_option: "+1"
    )
    installed_utility = @bram.installed_cyberware.add_item!(
      name: "Smartlink",
      item_category: "cyberware",
      cyberware_subtypes: [ "utility" ]
    )

    get party_path(@party)
    assert_response :success
    assert_select "[title='Bulky (2 slots)']", count: 0
    assert_select "#card_item_#{weapon.id} span[aria-label='Weapon']"
    assert_select "#card_item_#{hack.id} span[aria-label='Hack']"
    assert_select "#card_item_#{armor.id} span[aria-label='Armor']"
    assert_select "#card_item_#{buffer.id} span[aria-label='Buffer']"
    assert_select "#card_item_#{packed_cyber.id} span[aria-label='Cyberware']"
    assert_select "#card_item_#{packed_cyber.id} span[aria-label='Weapon']", count: 0
    assert_select "#card_item_#{packed_cyber.id} span[aria-label='Armor']", count: 0
    assert_select "#card_item_#{gear.id} span[aria-label]", count: 0
    assert_select "#card_item_#{consumable.id} span[aria-label]", count: 0

    get character_path(@bram)
    assert_response :success
    assert_select "#card_item_#{installed_hybrid.id} span[aria-label='Weapon']"
    assert_select "#card_item_#{installed_hybrid.id} span[aria-label='Armor']"
    assert_select "#card_item_#{installed_hybrid.id} span[aria-label='Cyberware']", count: 0
    assert_select "#card_item_#{installed_buffer.id} span[aria-label='Buffer']"
    assert_select "#card_item_#{installed_utility.id} span[aria-label='Cyberware']", count: 0
  end

  test "inventory items, petty items, and conditions render swipe-to-delete and immovable condition wiring" do
    sword = @bram.pack.add_item!(name: "Longsword", slot_position: 0)
    halberd = @bram.pack.add_item!(name: "Halberd", slot_position: 2, bulky: true)
    coin = @bram.pack.add_item!(name: "Coin", petty: true)
    wound = @bram.add_condition!(:wound)
    vial = items(:trashed_vial)

    get party_path(@party)
    assert_response :success

    [ sword, halberd, coin ].each do |item|
      assert_select "#card_item_#{item.id}" do
        assert_select "[data-controller='swipe-delete'].swipe-reveal" do
          assert_select "form[action='#{item_trashing_path(item)}'] button[data-swipe-delete-target='deleteButton'][aria-label='Confirm delete #{item.name}'] svg"
        end
      end
    end

    assert_select "[data-drop-kind='slot'][data-immovable-slot='true']" do
      assert_select "#edit_item_#{wound.id}" do
        assert_select "[data-item-id='#{wound.id}'][data-item-immovable='true'][data-action='click->inventory-move#handleItemClick dragstart->inventory-move#preventNativeDrag']" do
          assert_select "[data-move-view-action] a[data-move-view-trigger][href='#{character_condition_path(@bram, wound)}'][data-turbo-frame='item_editor_frame']"
        end
        assert_select "form[action='#{character_condition_path(@bram, wound)}'] button[data-swipe-delete-target='deleteButton'][aria-label='Confirm delete #{wound.display_name}'] svg"
      end
    end

    get character_path(@bram)
    assert_response :success
    assert_select "#party_trash[data-drop-kind='trash']" do
      assert_select "[data-item-id='#{vial.id}']", text: /#{vial.name}/
    end
  end

  test "slotted items use fixed height and render ordered below-name tag overflow rows" do
    plain = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0)
    weapon = @bram.pack.add_item!(
      name: "Heavy Carbine",
      slot_position: 1,
      die_sides: 8,
      tag_names: %w[ autofire precise slow blast ]
    )
    armor = @bram.pack.add_item!(
      name: "Brigandine",
      slot_position: 2,
      item_category: "protection",
      protection_type: "armor",
      protection_option: "2",
      tag_names: %w[ slow ]
    )
    consumable = @bram.pack.add_item!(
      name: "Oil Flask",
      slot_position: 3,
      uses_max: 3,
      tag_names: %w[ blast ]
    )

    get party_path(@party)
    assert_response :success

    assert_select "[data-drop-kind='slot'].h-16", minimum: 10

    assert_select "#card_item_#{plain.id}" do
      assert_select "[data-controller='tag-overflow']", count: 0
    end

    assert_select "#card_item_#{weapon.id} [data-controller='tag-overflow']" do
      assert_select "a[href='#{item_path(weapon)}']", count: 0
      assert_select "[data-tag-overflow-target='tag'][data-tag-label='d8']"
      assert_select "[data-tag-overflow-target='tag'].italic", count: 4 do |elements|
        assert_equal %w[ autofire blast precise slow ], elements.map { |el| el.text.strip }
      end
      assert_select "[data-tag-overflow-target='tag']", count: 5 do |elements|
        assert_equal [ "d8", "autofire", "blast", "precise", "slow" ], elements.map { |el| el["data-tag-label"] }
      end
      assert_select "[data-tag-overflow-target='more'][data-overflow-hidden='true']", count: 1
    end

    assert_select "#card_item_#{armor.id} [data-controller='tag-overflow'] [data-tag-overflow-target='tag']" do |elements|
      assert_equal [ "2 Armor", "slow" ], elements.map { |el| el["data-tag-label"] }
    end

    assert_select "#card_item_#{consumable.id} [data-controller='tag-overflow'] [data-tag-overflow-target='tag']" do |elements|
      assert_equal [ "3 uses", "blast" ], elements.map { |el| el["data-tag-label"] }
    end
  end
end
