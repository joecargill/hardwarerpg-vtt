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
    assert_select "title", /Terminal/
    assert_select "[data-section-toggle-key-value='party-#{@party.id}-members'] details a[href='#{new_party_character_path(@party)}']", text: /Blank Character/
    assert_select "[data-section-toggle-key-value='party-#{@party.id}-members'] details a[href='#{new_party_character_path(@party, mode: "generated")}']", text: /Generated Character/
    assert_select "header button[aria-label='Open navigation menu'] svg"
    assert_select "[data-section-toggle-key-value='party-#{@party.id}-members'] a[href='#{party_trash_path(@party)}']", text: /Trash/
    assert_select "h2", text: /Storage\s*\(0\/38\)/
    assert_select "h3", "Bram"
    assert_select "#character_#{@bram.id} header a[href='#{character_path(@bram)}'][aria-label='#{@bram.name}'] svg[aria-hidden='true']"
    assert_select "h3", "Car"
    assert_select "a[href='#{party_character_path(@party, @bram)}'], form[action='#{party_character_path(@party, @bram)}']", count: 0
    assert_select "#installed_cyberware_character_#{@bram.id}", count: 0
    assert_select "#character_#{@bram.id} [title='Armor'] span.sr-only", text: "Armor"
    assert_select "#character_#{@bram.id} [title='Buffer'] span.sr-only", text: "Buffer"
    assert_select "#character_#{@bram.id} header .justify-between" do
      assert_select "span", text: /Inventory/
      assert_select "span", text: "(0/10)"
      assert_select "#gold_character_#{@bram.id}"
    end
    assert_select "#character_#{@bram.id} a[href='#{new_character_condition_path(@bram)}'][data-turbo-frame='item_editor_frame'][aria-label='Add Condition']", text: "+ Condition"
    assert_select "#container_#{@car.id} header", text: /Car\s*\(0\/6\)/
    assert_select "[data-controller~='view-mode']" do
      assert_select "button[aria-label='Gallery view'][aria-pressed='true'] svg"
      assert_select "button[aria-label='List view'][aria-pressed='false'] svg"
      assert_select "[data-view-mode-target='gallery'] #character_#{@bram.id}"
      assert_select "[data-view-mode-target='list'].hidden .max-w-5xl #list_row_character_#{@bram.id}" do
        assert_select "a[href='#{character_path(@bram)}']", text: "Bram"
        assert_select "a[href='#{edit_character_gold_path(@bram)}']", count: 0
        assert_select "a[href='#{new_character_condition_path(@bram)}']", count: 0
        assert_select "span", text: "Inventory"
        assert_select "span", text: "0/10"
        assert_select "span[title='Installed Cyberware']", text: /\+0/
      end
    end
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

  test "PATCH move rejects converting a slotted item to petty while preserving petty move between containers" do
    chalk = @bram.pack.add_item!(name: "Chalk", slot_position: 1, item_category: "gear")
    coin = @bram.pack.add_item!(name: "Lucky Coin", petty: true, item_category: "gear")

    patch item_move_path(chalk),
          params: { container_id: @bram.pack.id, petty: true },
          as: :json

    assert_response :unprocessable_entity
    assert_not chalk.reload.petty?
    assert_equal 1, chalk.slot_position

    patch item_move_path(chalk),
          params: { container_id: characters(:lyra).pack.id, petty: true },
          as: :json

    assert_response :unprocessable_entity
    assert_equal @bram.pack, chalk.reload.container
    assert_not chalk.petty?

    patch item_move_path(chalk),
          params: { container_id: @bram.pack.id, petty: true }

    assert_redirected_to party_path(@party)
    assert_not chalk.reload.petty?

    patch item_move_path(coin),
          params: { container_id: @car.id },
          as: :json

    assert_response :ok
    assert_equal @car, coin.reload.container
    assert coin.petty?
    assert_nil coin.slot_position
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
    assert_select "a[href='#{edit_character_gold_path(@bram)}'][data-turbo-frame='item_editor_frame']", count: 1
    assert_select "#character_#{@bram.id} header a[href='#{edit_character_gold_path(@bram)}'][data-turbo-frame='item_editor_frame']"

    get edit_character_gold_path(@bram), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "form[action='#{character_gold_path(@bram)}'][method='post']" do
        assert_select "input[type='hidden'][name='gold'][value='#{@bram.gold}']"
        assert_select "span.field-label", text: "Current"
        assert_select "[data-gold-modal-current]", text: @bram.gold.to_s
        assert_select ".modal-body" do
          assert_select "span.field-label", text: "Changes"
          assert_select "ul[data-gold-modal-target='historyList']"
          assert_select "input[name='amount']", count: 0
        end
        assert_select ".modal-body + div" do
          assert_select "input[type='number'][name='amount']"
          assert_select "input[name='amount'][data-autofocus]", count: 0
          assert_select "button[type='button'][data-action='click->stepper#decrement']"
          assert_select "button[type='button'][data-action='click->stepper#increment']"
          assert_select "button[type='button'][data-action='click->gold-modal#incrementAmount']", count: 6
          assert_select ".grid.grid-cols-2 > button[type='button'].btn-positive:first-child[data-action='click->gold-modal#add']", text: /Add/
          assert_select ".grid.grid-cols-2 > button[type='button'].btn-danger:last-child[data-action='click->gold-modal#remove']", text: /Remove/
        end
        assert_select ".modal-body ~ div .flex.items-baseline.justify-between" do
          assert_select "[data-gold-modal-total]", text: @bram.gold.to_s
          assert_select "[data-gold-modal-diff].text-right.text-ink-muted", text: ""
        end
        assert_select "footer.modal-footer > .modal-footer-row" do
          assert_select "button[type='button']", text: "Cancel"
          assert_select "input[type='submit'][value='Save']"
        end
      end
    end

    get edit_party_gold_path(@party), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "#{@party.name} Bank"
      assert_select "form[action='#{party_gold_path(@party)}'][method='post']" do
        assert_select "input[type='hidden'][name='gold'][value='#{@party.gold}']"
        assert_select "[data-gold-modal-total]", text: @party.gold.to_s
        assert_select "footer.modal-footer input[type='submit'][value='Save']"
      end
    end

    patch character_gold_path(@bram), params: { delta: 5 }
    assert_equal 30, @bram.reload.gold

    patch party_gold_path(@party), params: { gold: 350 }
    assert_equal 350, @party.reload.gold
  end

  test "creds display compact rounded-down values on sheets and exact comma-formatted values in modal" do
    @bram.set_gold!(999)
    get character_path(@bram)
    assert_response :success
    assert_select "#gold_character_#{@bram.id}" do
      assert_select "> span", text: "Creds"
      assert_select "> a[href='#{edit_character_gold_path(@bram)}'].panel-module-bar-action", text: "999"
    end

    {
      1_000 => "1.0k",
      1_099 => "1.0k",
      1_111 => "1.1k",
      11_111 => "11.1k",
      999_999 => "999.9k",
      1_000_000 => "1.0M",
      1_299_999 => "1.2M",
      999_999_999 => "999.9M",
      1_000_000_000 => "1.0B",
      1_999_999_999 => "1.9B"
    }.each do |amount, expected|
      @bram.set_gold!(amount)
      get party_path(@party)
      assert_response :success
      assert_select "#gold_character_#{@bram.id} a", text: expected
    end

    @bram.set_gold!(1_000_000)
    get edit_character_gold_path(@bram), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "header p", count: 0
    assert_select "[data-gold-modal-current]", text: "1,000,000"
    assert_select "[data-gold-modal-total]", text: "1,000,000"
    assert_select "[data-gold-modal-target='historyEmpty']", text: "None yet."
    assert_select "input[type='hidden'][name='gold'][value='1000000']"

    patch character_gold_path(@bram), params: { gold: 1111 }
    assert_equal 1111, @bram.reload.gold
  end

  test "creating, editing, and deleting shared storage containers via modal" do
    get party_path(@party)
    assert_response :success
    assert_select "h2", text: /Storage/
    assert_select "a[href='#{new_party_container_path(@party)}'][data-turbo-frame='item_editor_frame']", text: "+ Container"
    assert_select "##{ActionView::RecordIdentifier.dom_id(@car)} header a[href='#{edit_party_container_path(@party, @car)}'][data-turbo-frame='item_editor_frame']"

    get new_party_container_path(@party, preset: "van"), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "New Container"
      assert_select "input[name='container[name]'][value='Van'][required]"
      assert_select "input[type='number'][name='container[capacity]'][value='10']"
    end

    get new_party_container_path(@party), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "New Container"
      assert_select "[data-catalog-autocomplete-items-value]" do |elements|
        suggestions = JSON.parse(elements.first["data-catalog-autocomplete-items-value"]).map { |entry| entry["name"] }
        assert_includes suggestions, "Motorcycle"
        assert_includes suggestions, "Armored Van"
        assert_includes suggestions, "Attack Helicopter"
        assert_includes suggestions, "Canal Boat"
        assert_not_includes suggestions, "Metro ticket"
        assert_not_includes suggestions, "Taxi service"
      end
      assert_select "input[name='container[name]'][role='combobox'][aria-controls='container_suggestions_listbox'][required]"
      assert_select "input[type='number'][name='container[capacity]']"
      assert_select "button[type='button'][data-action='click->stepper#decrement']"
      assert_select "button[type='button'][data-action='click->stepper#increment']"
      assert_select "footer.modal-footer > .modal-footer-row" do
        assert_select "button.w-full", text: "Cancel"
        assert_select "input[type='submit'][value='Add Container'].w-full"
      end
    end

    assert_difference -> { @party.containers.count }, 2 do
      post party_containers_path(@party), params: { container: { name: "Armored Van", capacity: 10, kind: "van" } }
      post party_containers_path(@party), params: { container: { name: "Safehouse", capacity: 12 } }
    end

    armored_van = @party.containers.find_by!(name: "Armored Van")
    assert_equal 10, armored_van.capacity
    assert_equal 12, @party.containers.find_by!(name: "Safehouse").capacity

    rope = armored_van.add_item!(name: "Grapple Line", slot_position: 8)
    get edit_party_container_path(@party, armored_van), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "h2", text: "Edit Container"
    assert_select "form[action='#{party_container_path(@party, armored_van)}'][data-turbo-confirm] button", text: "Remove Container"

    # Shrinking capacity below occupied count fails cleanly
    patch party_container_path(@party, armored_van), params: { container: { name: "Small Van", capacity: 0 } }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_equal "Armored Van", armored_van.reload.name

    # Shrinking capacity to 4 compacts out-of-bounds item into slot 0
    patch party_container_path(@party, armored_van), params: { container: { name: "Compact Van", capacity: 4 } }
    assert_redirected_to party_path(@party)
    assert_equal "Compact Van", armored_van.reload.name
    assert_equal 4, armored_van.capacity
    assert_equal 0, rope.reload.slot_position

    # Duplicate shared container name is rejected with 422
    assert_no_difference -> { @party.containers.count } do
      post party_containers_path(@party), params: { container: { name: "Compact Van", capacity: 6 } }, headers: { "Turbo-Frame" => "item_editor_frame" }
    end
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /already used by another container/

    # Deleting shared container moves its items to Trash instead of deleting them permanently
    assert_difference -> { @party.containers.count }, -1 do
      assert_no_difference -> { Item.count } do
        delete party_container_path(@party, armored_van)
      end
    end
    assert_redirected_to party_path(@party)
    assert rope.reload.trashed?
    assert_nil rope.container_id
    assert_equal "Compact Van", rope.source_label

    # Trashed item from a deleted container can still be restored to another available container
    delete item_trashing_path(rope)
    assert_redirected_to party_path(@party)
    assert rope.reload.active?
    assert_not_nil rope.container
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

  test "viewing standalone character sheet shows enlarged avatar, current/max stats, same-row Armor/Buffer, and stacked action buttons" do
    get character_path(@bram)
    assert_response :success
    assert_select "h1", "Bram"
    assert_select "header span", text: "(you)"
    assert_select "header a[href='#{party_path(@party)}']", text: @party.name
    assert_select "header #avatar_character_#{@bram.id}.h-16.w-16.sm\\:h-20.sm\\:w-20 svg[aria-hidden='true']"
    assert_select "#character_#{@bram.id} a[href='#{party_trash_path(@party, character_id: @bram.id)}']", count: 1
    assert_select "#stats_character_#{@bram.id}.stat-module" do
      assert_select "h2.stat-module-heading", text: "Attributes"
      assert_select ".stat-module-grid .stat-tile.stat-module-tile", count: 6
    end
    assert_select "#agility_character_#{@bram.id}.stat-tile.stat-module-tile" do
      assert_select "span.font-sans", text: "AGL"
      assert_select "[data-stat-current]", text: "11"
      assert_select "span", text: "Max 11"
    end
    assert_select "#body_character_#{@bram.id}.stat-tile.stat-module-tile" do
      assert_select "span.font-sans", text: "BOD"
      assert_select "[data-stat-current]", text: "14"
      assert_select "span", text: "Max 14"
    end
    assert_select "#control_character_#{@bram.id}.stat-tile.stat-module-tile" do
      assert_select "span.font-sans", text: "CTL"
      assert_select "[data-stat-current]", text: "9"
      assert_select "span", text: "Max 9"
    end
    assert_select "#stamina_character_#{@bram.id}.stat-tile.stat-module-tile" do
      assert_select "span.font-sans", text: "Stamina"
      assert_select "[data-stat-current]", text: @bram.stamina.to_s
      assert_select "span", text: "Max #{@bram.stamina_max}"
    end
    assert_select "#stats_character_#{@bram.id} .stat-module-defenses" do
      assert_select "#armor_character_#{@bram.id}.stat-tile.stat-module-tile.stat-module-defense", text: /0/
      assert_select "#buffer_character_#{@bram.id}.stat-tile.stat-module-tile.stat-module-defense", text: /0/
    end
    assert_select "#character_#{@bram.id}.panel-module header .justify-between" do
      assert_select "span", text: /Inventory/
      assert_select "span", text: "(0/10)"
      assert_select "#gold_character_#{@bram.id} a.panel-module-bar-action"
    end
    assert_select "#character_#{@bram.id}.panel-module header .grid.grid-cols-2" do
      assert_select "> *:first-child[href='#{party_trash_path(@party, character_id: @bram.id)}'][data-turbo-frame='item_editor_frame']", text: "Trash (1)"
      assert_select "> *:last-child[href='#{new_character_condition_path(@bram)}'][data-turbo-frame='item_editor_frame'][aria-label='Add Condition']", text: "+ Condition"
    end
    assert_select "#installed_cyberware_character_#{@bram.id}.panel-module[data-drop-kind='cyberware']" do
      assert_select "h2.panel-module-title", text: "Cyberware"
      assert_select ".panel-module-meta", text: "0 installed"
    end

    @bram.installed_cyberware.add_item!(name: "Glamour Hair", item_category: "cyberware", cyberware_subtypes: [ "cosmetic" ], cyberware_cosmetic: true, cyberware_ctl_cost: 0)
    get character_path(@bram)
    assert_response :success
    assert_select "#installed_cyberware_character_#{@bram.id} .panel-module-meta", text: "1 installed"

    @bram.installed_cyberware.add_item!(name: "Cybereyes", item_category: "cyberware")
    @bram.installed_cyberware.add_item!(name: "Smartlink", item_category: "cyberware")
    get character_path(@bram)
    assert_response :success
    assert_select "#installed_cyberware_character_#{@bram.id} .panel-module-meta", text: "3 installed (-2 Max CTL)"
  end

  test "party view has collapsible Party Members section, per-container Shared Storage toggles, and dense grid" do
    get party_path(@party)
    assert_response :success
    assert_select "[data-section-toggle-key-value='party-#{@party.id}-members']" do
      assert_select "button[data-action='click->section-toggle#toggle'][data-move-passthrough='true'][aria-label='Toggle Party Members'][aria-controls='party_#{@party.id}_members_content']"
      assert_select "#party_#{@party.id}_members_content[data-section-toggle-target='content']"
      assert_select "details[data-controller='popover'][data-action='toggle->popover#toggle'] [data-popover-target='panel']"
      assert_select "[role='group'][aria-label='Party Members view mode'][data-section-toggle-hide-on-mobile-collapse='true']"
      assert_select "a[href='#{party_trash_path(@party)}'][data-section-toggle-hide-on-mobile-collapse='true']"
    end
    assert_select "[data-section-toggle-key-value='party-#{@party.id}-storage']" do
      assert_select "button[data-action='click->section-toggle#toggle'][data-move-passthrough='true'][aria-label='Toggle Storage'][aria-controls='party_#{@party.id}_storage_content']"
      assert_select "#party_#{@party.id}_storage_content[data-section-toggle-target='content']"
      assert_select "a[href='#{new_party_container_path(@party)}'] + a[href='#{party_trash_path(@party)}'][data-section-toggle-hide-on-collapse='true']"
      assert_select "#shared_creds_party_#{@party.id}.panel-module" do
        assert_select "h3.panel-module-title", text: "Bank"
        assert_select "#gold_party_#{@party.id}" do
          assert_select "a[href='#{edit_party_gold_path(@party)}'][data-turbo-frame='item_editor_frame'][aria-label='Edit Bank (#{@party.gold})']", text: @party.gold.to_s
          assert_select "span", text: "creds"
        end
      end
    end
    assert_select "details[data-controller='popover'][data-action='toggle->popover#toggle'] summary", text: /\+ Character/
    assert_select "#character_#{@bram.id}.panel-module" do
      assert_select "header .panel-module-bar h3.panel-module-title a[href='#{character_path(@bram)}']", text: @bram.name
      assert_select "header .grid-cols-6 > div:nth-child(1) span", text: "AGL"
      assert_select "header .grid-cols-6 > div:nth-child(2) span", text: "BOD"
      assert_select "header .grid-cols-6 > div:nth-child(3) span", text: "CTL"
      assert_select "header .grid-cols-6 > div:nth-child(4) span", text: "Stamina"
      assert_select "header span[title='Installed Cyberware']", text: /\+0/
      assert_select "header .panel-module-actions"
    end
    assert_select "#character_#{characters(:pip).id}.panel-module header .panel-module-bar .panel-module-meta", text: "(Unassigned)", count: 0
    assert_select "#container_#{@car.id}.panel-module[data-controller='section-toggle'][data-section-toggle-key-value='party-#{@party.id}-container-#{@car.id}'][data-section-toggle-default-collapsed-mobile-value='true']" do
      assert_select "header .panel-module-bar" do
        assert_select "button.panel-module-bar-toggle[data-action='click->section-toggle#toggle'][data-section-toggle-target='button'][data-move-passthrough='true'][aria-expanded='true'][aria-controls='content_container_#{@car.id}'][aria-label='Toggle Car']"
        assert_select "h3.panel-module-title", text: "Car"
        assert_select ".panel-module-meta", text: "(0/6)"
        assert_select "a.panel-module-bar-action[href='#{edit_party_container_path(@party, @car)}']"
      end
      assert_select "#content_container_#{@car.id}[data-section-toggle-target='content'] .grid-flow-dense"
    end
    assert_select "[data-view-mode-target='list'] section#list_row_character_#{@bram.id}.panel-module header .panel-module-bar" do
      assert_select "h3.panel-module-title a[href='#{character_path(@bram)}']", text: @bram.name
      assert_select "[data-character-background].panel-module-meta", text: @bram.background_name
    end
    assert_select "[data-drop-kind='petty']", count: 0
    assert_select "#container_#{@car.id} [data-petty-list] a[href='#{new_container_item_path(@car, petty: true)}'][aria-label='Add petty item']", text: "+"
    assert_select "#character_#{@bram.id} [data-petty-list].flex.flex-wrap"
    assert_select "#character_#{@bram.id} .grid-cols-2"

    @party.update!(gold: 1_100)
    get party_path(@party)
    assert_response :success
    assert_select "#shared_creds_party_#{@party.id} #gold_party_#{@party.id}" do
      assert_select "a[href='#{edit_party_gold_path(@party)}'][title='Edit Bank (1,100)']", text: "1.1k"
      assert_select "span", text: "creds"
    end
  end

  test "party view renders deprived and status alert badges inside character stats box" do
    @bram.deprive!
    @bram.update!(stamina: 0)

    get party_path(@party)
    assert_response :success
    assert_select "#character_#{@bram.id}.panel-module header .panel-module-bar [data-character-deprived]", count: 0
    assert_select "#character_#{@bram.id}.panel-module header .panel-module-bar [data-character-status]", count: 0
    assert_select "#character_#{@bram.id}.panel-module header .grid-cols-6 ~ div" do
      assert_select "[data-character-deprived]", text: "Deprived"
      assert_select "[data-character-status]", text: "Exposed"
    end
  end

  test "adjusting character stats via PATCH" do
    patch character_stat_path(@bram, :body), params: { delta: -1 }
    assert_redirected_to character_path(@bram)
    assert_equal 13, @bram.reload.body
  end

  test "adding, updating, and removing wound and strain via RESTful conditions resource" do
    get new_character_condition_path(@bram), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "Add Condition"
      assert_select "input[type='radio'][name='kind']", count: 3
      assert_select "input[type='radio'][name='kind'][value='fatigue'][checked]"
      assert_select "input[type='submit'][value='Add']"
      assert_select "[data-condition-form-target='detailsPanel'].hidden"
    end

    assert_difference -> { @bram.pack.items.active.fatigues.count }, 1 do
      post character_conditions_path(@bram), params: { kind: "fatigue" }
    end
    @bram.pack.items.active.fatigues.destroy_all

    get new_character_condition_path(@bram, kind: "wound"), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "Add Condition"
      assert_select "input[type='radio'][name='kind']", count: 3
      assert_select "input[type='radio'][name='kind'][value='wound'][checked]"
      assert_select "span.choice-pill", minimum: 6
      assert_select "input[type='submit'][value='Add']"
      assert_select "[data-condition-form-tables-value]" do |elements|
        tables = JSON.parse(elements.first["data-condition-form-tables-value"])
        assert tables.key?("wound")
        assert tables.key?("strain")
      end
      assert_select "[data-condition-form-target='detailsPanel']:not(.hidden)"
      assert_select "[data-condition-form-target='woundSourcePanel']:not(.hidden) input[type='radio'][name='condition_source']:not([disabled])", count: 3
      assert_select "[data-condition-form-target='strainSourcePanel'].hidden input[name='condition_source'][disabled]"
      assert_select "[data-condition-form-target='previewEffect']"
    end

    get new_character_condition_path(@bram, kind: "strain"), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "Add Condition"
      assert_select "input[type='radio'][name='kind'][value='strain'][checked]"
      assert_select "input[type='submit'][value='Add']"
      assert_select "[data-condition-form-target='detailsPanel']:not(.hidden)"
      assert_select "[data-condition-form-target='woundSourcePanel'].hidden input[type='radio'][name='condition_source'][disabled]", count: 3
      assert_select "[data-condition-form-target='strainSourcePanel']:not(.hidden)" do
        assert_select "input[type='radio'][name='condition_source'][value='stress'][checked]:not([disabled])"
        assert_select "span", text: "Stress"
      end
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
    assert_equal 0, wound.slot_position
    assert_equal 2, strain.condition_value
    assert_equal "stress", strain.condition_source
    assert_equal 1, strain.slot_position

    patch character_condition_path(@bram, strain), params: { condition_value: 11 }
    assert_redirected_to character_path(@bram)
    assert_equal 2, strain.reload.condition_value

    patch character_condition_path(@bram, strain), params: { delta: 5 }
    assert_redirected_to character_path(@bram)
    assert_equal 2, strain.reload.condition_value

    get character_path(@bram)
    assert_response :success
    assert_select "a.font-medium:not(.italic)", text: "Wound (4)"
    assert_select "a.font-medium:not(.italic)", text: "Strain (2)"
    assert_select "p", text: "Heavy blood loss"

    get character_condition_path(@bram, wound), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "header button[aria-label='Close']"
    assert_select "footer form[action='#{character_condition_path(@bram, wound)}'] button[aria-label='Remove #{wound.display_name}']", text: /Remove/

    assert_difference -> { @bram.pack.items.active.conditions.count }, -2 do
      delete character_condition_path(@bram, wound)
      delete character_condition_path(@bram, strain)
    end
    assert_redirected_to character_path(@bram)
  end

  test "conditions controller redirects back to party and character views for Turbo 8 morphing" do
    post character_conditions_path(@bram),
         params: { kind: "wound", condition_value: 1, condition_source: "gunshot" },
         headers: { "HTTP_REFERER" => party_path(@party) }
    assert_redirected_to party_path(@party)
    follow_redirect!
    assert_response :success
    assert_select "#character_#{@bram.id}", text: /Wound \(1\)/

    wound = @bram.pack.items.active.wounds.first!
    patch character_condition_path(@bram, wound),
          params: { condition_value: 7, condition_source: "crushing" },
          headers: { "HTTP_REFERER" => party_path(@party) }
    assert_redirected_to party_path(@party)
    follow_redirect!
    assert_response :success
    assert_select "#character_#{@bram.id}", text: /Wound \(1\)/
    assert_equal 1, wound.reload.condition_value
    assert_equal "crushing", wound.condition_source

    delete character_condition_path(@bram, wound),
           headers: { "HTTP_REFERER" => party_path(@party) }
    assert_redirected_to party_path(@party)
    assert_response :see_other
    follow_redirect!
    assert_response :success
    assert_select "#character_#{@bram.id} a", text: /Wound \(1\)/, count: 0

    9.times { |i| @bram.pack.add_item!(name: "Gear #{i}", slot_position: i) }
    post character_conditions_path(@bram),
         params: { kind: "strain" },
         headers: { "HTTP_REFERER" => character_path(@bram) }
    assert_redirected_to character_path(@bram)
    follow_redirect!
    assert_response :success
    assert_select "#character_#{@bram.id}" do
      assert_select "h3", count: 0
      assert_select "a[href='#{party_trash_path(@party, character_id: @bram.id)}']", text: "Trash (1)"
    end
    assert_select "#stats_character_#{@bram.id} #stamina_character_#{@bram.id} [data-stat-current]", text: "0"
    assert_select "#status_alert_character_#{@bram.id}[role='status'][data-character-status].order-last.w-full", text: "Encumbered"

    strain = @bram.pack.items.active.strains.first!
    delete character_condition_path(@bram, strain),
           headers: { "HTTP_REFERER" => character_path(@bram) }
    assert_redirected_to character_path(@bram)
    assert_response :see_other
    follow_redirect!
    assert_response :success
    assert_select "#stats_character_#{@bram.id} #stamina_character_#{@bram.id} [data-stat-current]", text: @bram.stamina.to_s
    assert_select "#status_alert_character_#{@bram.id}[role='status'][data-character-status]", count: 0
  end

  test "condition modal renders read-only severity, source selector, and ruleset effect" do
    wound = @bram.add_condition!(:wound, value: 1, source: "gunshot")

    get character_condition_path(@bram, wound), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "Wound (1)"
      assert_select "form[action='#{character_condition_path(@bram, wound)}'] button[aria-label='Remove #{wound.display_name}'] svg"
      assert_select "button[aria-label='Close']"
      assert_select "button[aria-label='Decrease #{wound.condition_label}']", count: 0
      assert_select "button[aria-label='Increase #{wound.condition_label}']", count: 0
      assert_select "form[action='#{character_condition_path(@bram, wound)}'][data-keep-dialog-open='true']", count: 3
      assert_select "p", text: wound.condition_effect
    end

    patch character_condition_path(@bram, wound),
          params: { delta: 1 },
          headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_equal 1, wound.reload.condition_value
    assert_select "turbo-frame#item_editor_frame span.text-4xl", text: "1"

    patch character_condition_path(@bram, wound),
          params: { condition_source: "cutting" },
          headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_equal "cutting", wound.reload.condition_source

    patch character_condition_path(@bram, wound),
          params: { condition_value: 12 },
          headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_equal 1, wound.reload.condition_value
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
    assert_select "a[href='#{new_container_item_path(@bram.pack, slot_position: 0, petty: false)}'][data-turbo-frame='item_editor_frame'][aria-label='Add item to slot 1']" do
      assert_select "span", text: "1"
      assert_select ".slot-empty-plus", text: "+"
    end
    assert_select "a[href='#{new_container_item_path(@bram.pack, petty: true)}'][data-turbo-frame='item_editor_frame'][aria-label='Add petty item']", text: "+"

    get new_container_item_path(@bram.pack), params: { slot_position: 3, name: "Carbine" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame"
    assert_select "[data-catalog-autocomplete-items-value]" do |elements|
      payload = JSON.parse(elements.first["data-catalog-autocomplete-items-value"])
      keys = payload.map { |entry| entry["key"] }
      assert_includes keys, "kuang-x20-assault-rifle"
      assert_includes keys, "medkit"
      assert_includes keys, "subdermal-armor"
      assert_includes keys, "ping"
    end
    assert_select "input[name='item[name]'][value='Carbine'][role='combobox'][aria-controls='catalog_suggestions_listbox']"
    assert_select "input[type='radio'][name='item[item_category]']", count: 6
    assert_select "input[type='checkbox'][name='item[cyberware_subtypes][]']", count: 5
    assert_select "input[type='hidden'][name='item[trigger_die_sides]'][value='4']"
    assert_select "textarea[name='item[trigger_effect]']"
    assert_select "input[type='checkbox'][name='protection_types[]'][value='armor'][checked]"
    assert_select "input[type='checkbox'][name='protection_types[]'][value='buffer']:not([checked])"
    assert_select "input[type='hidden'][name='item[die_sides]'][value='4']"
    assert_select "input#item_dual_wield_toggle[type='checkbox'][data-action='change->item-form#toggleDualWield']"
    assert_select "label[for='item_dual_wield_toggle']", text: /Dual wield/
    assert_select "input[type='hidden'][name='item[armor_option]'][value='1']"
    assert_select "input[type='hidden'][name='item[buffer_option]'][value='']"
    assert_select "input#item_armor_bonus_toggle[type='checkbox'][data-action='change->item-form#syncArmor']"
    assert_select "input#item_buffer_bonus_toggle[type='checkbox'][data-action='change->item-form#syncBuffer']"
    assert_select "input[type='hidden'][name='item[uses_max]'][value='1']"

    assert_select "span", text: "Type"
    assert_select "textarea[name='item[description]'][data-item-form-target='descriptionInput']"
    assert_select "span", text: "Size"
    assert_select "input[type='radio'][name='item_size']", count: 3
    assert_select "input#item_size_standard[type='radio'][value='standard'][checked]"
    assert_select "input[type='hidden'][name='item[bulky]'][value='0']"
    assert_select "input[type='hidden'][name='item[petty]'][value='0']"

    get new_container_item_path(@bram.pack), params: { petty: "1", name: "Charm" }
    assert_response :success
    assert_select "input[name='item[name]'][value='Charm']"
    assert_select "textarea[name='item[description]'][data-item-form-target='descriptionInput']"
    assert_select "input#item_size_petty[type='radio'][value='petty'][checked]"
    assert_select "input[type='hidden'][name='item[petty]'][value='1']"
    assert_select "[data-item-form-target='gearTagsPanel'].hidden"
    assert_select "[data-item-form-target='nonPettyCategoryOption'].hidden", count: 4

    get new_container_item_path(@bram.installed_cyberware)
    assert_response :success
    assert_select "textarea[name='item[description]'][data-item-form-target='descriptionInput']"

    # Creating from a slot with petty=true places in Petty; removing petty moves to slot
    post container_items_path(@bram.pack), params: {
      item: { name: "Pocket Lighter", description: "Windproof flame.", slot_position: 4, petty: "1", item_category: "gear" }
    }
    lighter = @bram.pack.items.active.find_by!(name: "Pocket Lighter")
    assert lighter.petty?
    assert_nil lighter.slot_position
    assert_equal "Windproof flame.", lighter.description

    get edit_item_path(lighter)
    assert_response :success
    assert_select "textarea[name='item[description]'][data-item-form-target='descriptionInput']", text: "Windproof flame."

    patch item_path(lighter), params: { item: { name: "Pocket Lighter", description: "Updated flame note.", petty: "0", item_category: "gear" } }
    assert_redirected_to party_path(@party)
    assert_not lighter.reload.petty?
    assert_not_nil lighter.slot_position
    assert_equal "Updated flame note.", lighter.description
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
          armor_option: "2",
          tag_names: [ "", "slow" ]
        }
      }
    end
    assert_redirected_to party_path(@party)

    armor = @bram.pack.item_at(0)
    assert_equal "protection", armor.item_category
    assert_equal "2", armor.armor_option
    assert_nil armor.buffer_option
    assert_equal %w[ slow ], armor.tag_names
    assert_not armor.equipped?

    cyberdeck = @bram.pack.add_item!(
      name: "Kuang MK.1 Cyberdeck",
      slot_position: 2,
      item_category: "protection",
      buffer_option: "+2"
    )
    assert_equal 0, @bram.armor
    assert_equal 0, @bram.buffer

    get item_path(armor)
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "header" do
        assert_select "button[aria-label='Close']"
      end
      assert_select "footer" do
        assert_select "form[action='#{item_trashing_path(armor)}'] button[aria-label='Remove #{armor.name}'] svg"
        assert_select "a[href='#{edit_item_move_path(armor)}'][data-turbo-frame='item_editor_frame'][aria-label='Move #{armor.name}'] svg"
        assert_select "a[href='#{edit_item_path(armor)}'][data-turbo-frame='item_editor_frame'][aria-label='Edit #{armor.name}'] svg"
      end
      assert_select "h2", text: "Powered Armor"
      assert_select "span", text: "2 Armor"
      assert_select "form[action='#{item_equipping_path(armor)}'] button[role='switch'][aria-checked='false']", text: /Equipped/
      assert_select "p", text: "Reinforced alloy suit."
    end

    patch item_equipping_path(armor), params: { equipped: true }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "form[action='#{item_equipping_path(armor)}'] button[role='switch'][aria-checked='true']"
    assert_equal 2, @bram.armor

    patch item_equipping_path(armor), params: { equipped: false }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "form[action='#{item_equipping_path(armor)}'] button[role='switch'][aria-checked='false']"
    assert_equal 0, @bram.armor

    patch item_equipping_path(armor), params: { equipped: true }, headers: { "Turbo-Frame" => "item_editor_frame" }
    patch item_equipping_path(cyberdeck), params: { equipped: true }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_equal 2, @bram.armor
    assert_equal 2, @bram.buffer

    get item_path(armor)
    assert_response :success
    assert_select "turbo-frame#item_editor_frame [data-item-dialog-content].modal-dialog" do
      assert_select "> header.modal-header" do
        assert_select "p", text: "Bram's Pack"
      end
      assert_select "> .modal-body" do
        assert_select "span.field-label", text: "Description"
        assert_select "p", text: "Reinforced alloy suit."
      end
      assert_select "> footer.modal-footer a.btn-primary[href='#{edit_item_move_path(armor)}']", text: /Move/
    end

    get item_path(cyberdeck)
    assert_response :success
    assert_select "turbo-frame#item_editor_frame [data-item-dialog-content].modal-dialog > .modal-body" do
      assert_select "span.field-label", text: "Description", count: 0
      assert_select "p", text: "No description.", count: 0
    end

    get edit_item_move_path(armor)
    assert_response :success
    assert_select "turbo-frame#item_editor_frame [data-item-dialog-content].modal-dialog" do
      assert_select "> header.modal-header"
      assert_select "> form .modal-body"
    end

    get party_trash_path(@party)
    assert_response :success
    assert_select "turbo-frame#item_editor_frame [data-item-dialog-content].modal-dialog" do
      assert_select "> header.modal-header"
      assert_select "> .modal-body"
    end

    get edit_item_path(armor)
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "[data-item-dialog-content].modal-dialog" do
        assert_select "> header.modal-header"
        assert_select "form .modal-body"
        assert_select "form > footer.modal-footer > .modal-footer-row" do
          assert_select "a[href='#{item_path(armor)}'][data-turbo-frame='item_editor_frame']", text: "Cancel"
          assert_select "input[type='submit'][value='Save']"
        end
      end
      assert_select "input[type='radio'][name='item[item_category]'][value='protection'][checked]"
      assert_select "input[type='checkbox'][name='protection_types[]'][value='armor'][checked]"
      assert_select "input[type='checkbox'][name='protection_types[]'][value='buffer']:not([checked])"
      assert_select "input[type='hidden'][name='item[armor_option]'][value='2']"
      assert_select "input[type='hidden'][name='item[buffer_option]'][value='']"
      assert_select "input#item_armor_bonus_toggle:not([checked])"
    end

    # Install multi-subtype Cyberware directly into Installed Cyberware
    assert_difference -> { @bram.installed_cyberware.items.active.count }, 1 do
      post container_items_path(@bram.installed_cyberware), params: {
        item: {
          name: "Kinetic Barrier",
          item_category: "cyberware",
          cyberware_subtypes: [ "", "protection", "trigger" ],
          armor_option: "+1",
          trigger_die_sides: "4",
          trigger_effect: "Increase to +2 Armor until your next turn."
        }
      }
    end
    assert_equal 3, @bram.armor
    assert_equal 8, @bram.max_stat("control")

    barrier = @bram.installed_cyberware.items.active.last
    get item_path(barrier), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "button[role='switch'][aria-checked='true'][disabled]", text: /Always equipped while installed/
    assert_select "span", text: "d4"
    assert_select "p", text: "Increase to +2 Armor until your next turn."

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
    assert_nil armor.armor_value
    assert_nil armor.buffer_value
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
      armor_option: "2",
      description: "Secret party-hidden description",
      equipped: true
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
    assert_select "#character_#{@bram.id} header", text: /Arm/
    assert_select "#character_#{@bram.id} header", text: /Buf/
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
    assert_select "h1", "Characters"
    assert_select "header nav a[href='#{characters_path}']", text: "Characters"
    assert_select "#list_row_character_#{@bram.id}" do
      assert_select "a[href='#{character_path(@bram)}'][aria-label='#{@bram.name}'] svg[aria-hidden='true']"
      assert_select "h2 a[href='#{character_path(@bram)}']", text: "Bram"
      assert_select "a[href='#{party_path(@party)}']", text: @party.name
      assert_select "span[title='Armor']", text: /2/
      assert_select "span[title='Buffer']", text: /0/
      assert_select "span", text: "Inventory"
      assert_select "span", text: "4/10"
      assert_select "span[title='Installed Cyberware']", text: /\+0/
    end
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
    assert_select "[data-item-form-target='dieDisplay']", text: "d6+d6"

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

  test "below-name visual tags show type icons and Cyberware only outside Installed Cyberware" do
    weapon = @bram.pack.add_item!(name: "Shotgun", slot_position: 0, bulky: true, item_category: "weapon", die_sides: 8)
    hack = @bram.pack.add_item!(name: "Ping", slot_position: 2, item_category: "hack", die_sides: 4)
    armor = @bram.pack.add_item!(name: "Kevlar Vest", slot_position: 3, bulky: true, item_category: "protection", armor_option: "1")
    buffer = @bram.pack.add_item!(name: "Cyberdeck", slot_position: 5, bulky: true, item_category: "protection", buffer_option: "+1")
    packed_cyber = @bram.pack.add_item!(
      name: "Packed Barrier",
      slot_position: 7,
      item_category: "cyberware",
      cyberware_subtypes: %w[ protection trigger ],
      armor_option: "+1",
      trigger_die_sides: 4,
      trigger_effect: "Increase to +2 Armor."
    )
    gear = @bram.pack.add_item!(name: "Crowbar", slot_position: 8, item_category: "gear")
    consumable = @bram.pack.add_item!(name: "Medkit", slot_position: 9, item_category: "consumable", uses_max: 3)

    installed_hybrid = @bram.installed_cyberware.add_item!(
      name: "Kinetic Barrier",
      item_category: "cyberware",
      cyberware_subtypes: %w[ protection trigger ],
      armor_option: "+1",
      trigger_die_sides: 4,
      trigger_effect: "Increase to +2 Armor."
    )
    installed_weapon = @bram.installed_cyberware.add_item!(
      name: "Monowire",
      item_category: "cyberware",
      cyberware_subtypes: [ "weapon" ],
      die_sides: 6
    )
    installed_utility = @bram.installed_cyberware.add_item!(
      name: "Smartlink",
      item_category: "cyberware"
    )

    get party_path(@party)
    assert_response :success

    assert_select "#card_item_#{weapon.id} span[title='Roll d8']", text: "d8"
    assert_select "#card_item_#{hack.id} span[title='Hack d4']", text: "d4"
    assert_select "#card_item_#{armor.id} span[title='1 Armor']", text: "1 Armor"
    assert_select "#card_item_#{buffer.id} span[title='+1 Buffer']", text: "+1 Buffer"
    assert_select "#card_item_#{packed_cyber.id} span[title='Install']", text: "Install"
    assert_select "#card_item_#{packed_cyber.id} span[title='+1 Armor']", text: "+1 Armor"
    assert_select "#card_item_#{packed_cyber.id} span[title='Trigger d4']", text: "d4"
    assert_select "#card_item_#{gear.id} [data-controller='tag-overflow']", count: 0
    assert_select "#card_item_#{consumable.id} span", text: "3 uses"

    get character_path(@bram)
    assert_response :success
    assert_select "#card_item_#{installed_hybrid.id} span[title='Install']", count: 0
    assert_select "#card_item_#{installed_hybrid.id} span[title='+1 Armor']", text: "+1 Armor"
    assert_select "#card_item_#{installed_hybrid.id} span[title='Trigger d4']", text: "d4"
    assert_select "#card_item_#{installed_weapon.id} span[title='Roll d6']", text: "d6"
    assert_select "#card_item_#{installed_utility.id} [data-controller='tag-overflow']", count: 0
  end

  test "inventory items, petty items, and conditions render tap-to-move, whole-container targets, and swipe-to-delete" do
    sword = @bram.pack.add_item!(name: "Longsword", slot_position: 0)
    halberd = @bram.pack.add_item!(name: "Halberd", slot_position: 2, bulky: true)
    coin = @bram.pack.add_item!(name: "Coin", petty: true)
    wound = @bram.add_condition!(:wound)
    vial = items(:trashed_vial)

    get party_path(@party)
    assert_response :success

    assert_select "section#character_#{@bram.id}[data-drop-kind='container'][data-container-id='#{@bram.pack.id}']"
    assert_select "section#container_#{@car.id}[data-drop-kind='container'][data-container-id='#{@car.id}']"

    [ sword, halberd ].each do |item|
      assert_select "#card_item_#{item.id}" do
        assert_select "[data-item-id='#{item.id}'][data-item-container-id='#{@bram.pack.id}'][data-action='click->inventory-move#handleItemClick dragstart->inventory-move#preventNativeDrag']" do
          assert_select "button.item-move-handle[data-action='click->inventory-move#startMoveFromHandle'][aria-label='Move #{item.name}'] svg"
        end
        assert_select "[data-controller='swipe-delete'].swipe-reveal" do
          assert_select "form[action='#{item_trashing_path(item)}'] button[data-swipe-delete-target='deleteButton'][aria-label='Confirm remove #{item.name}'] svg"
        end
      end
    end

    assert_select "#card_item_#{coin.id}" do
      assert_select "[data-item-id='#{coin.id}'][data-item-container-id='#{@bram.pack.id}'][data-action='click->inventory-move#handleItemClick dragstart->inventory-move#preventNativeDrag']" do
        assert_select "button.item-move-handle", count: 0
      end
      assert_select "[data-controller='swipe-delete'].swipe-reveal" do
        assert_select "form[action='#{item_trashing_path(coin)}'] button[data-swipe-delete-target='deleteButton'][aria-label='Confirm remove #{coin.name}'] svg"
      end
    end

    assert_select "[data-drop-kind='slot'][data-container-id='#{@bram.pack.id}'][data-slot-position='#{wound.slot_position}']" do
      assert_select "#edit_item_#{wound.id}" do
        assert_select "[data-item-id='#{wound.id}'][data-item-container-id='#{@bram.pack.id}'][data-item-condition='true'][data-action='click->inventory-move#handleItemClick dragstart->inventory-move#preventNativeDrag']" do
          assert_select "a[href='#{character_condition_path(@bram, wound)}'][data-turbo-frame='item_editor_frame']", text: wound.display_name
          assert_select "button.item-move-handle", count: 0
        end
        assert_select "form[action='#{character_condition_path(@bram, wound)}'] button[data-swipe-delete-target='deleteButton'][aria-label='Confirm remove #{wound.display_name}'] svg"
      end
    end

    get character_path(@bram)
    assert_response :success
    assert_select "#party_trash", count: 0
    assert_select "a[href='#{party_trash_path(@party, character_id: @bram.id)}'][data-turbo-frame='item_editor_frame']", text: "Trash (1)"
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
      armor_option: "2",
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

  test "petty items append uses to item name instead of uses badge in all containers while modal remains unchanged" do
    pack_zip_ties = @bram.pack.add_item!(name: "Zip ties", petty: true, item_category: "consumable", uses_max: 3)
    car_flares = @car.add_item!(name: "Flares", petty: true, item_category: "consumable", uses_max: 2)
    slotted_medkit = @bram.pack.add_item!(name: "Medkit", slot_position: 0, item_category: "consumable", uses_max: 4)

    get party_path(@party)
    assert_response :success

    assert_select "#card_item_#{pack_zip_ties.id}" do
      assert_select "a[href='#{item_path(pack_zip_ties)}']", text: "Zip ties x3"
      assert_select "span.badge", text: /use/, count: 0
    end

    assert_select "#card_item_#{car_flares.id}" do
      assert_select "a[href='#{item_path(car_flares)}']", text: "Flares x2"
      assert_select "span.badge", text: /use/, count: 0
    end

    assert_select "#card_item_#{slotted_medkit.id}" do
      assert_select "a[href='#{item_path(slotted_medkit)}']", text: "Medkit"
      assert_select "span.badge", text: "4 uses"
    end

    get character_path(@bram)
    assert_response :success
    assert_select "#card_item_#{pack_zip_ties.id} a[href='#{item_path(pack_zip_ties)}']", text: "Zip ties x3"
    assert_select "#card_item_#{pack_zip_ties.id} span.badge", text: /use/, count: 0

    get item_path(pack_zip_ties), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "Zip ties"
      assert_select "span", text: "3/3 uses"
    end
  end

  test "character headers on character and party views display prioritized status alerts when stats reach 0" do
    get character_path(@bram)
    assert_response :success
    assert_select "header [role='status'][data-character-status]", count: 0

    @bram.update!(stamina: 0)
    get character_path(@bram)
    assert_response :success
    assert_select "header #status_alert_character_#{@bram.id}[role='status'][data-character-status].order-last.w-full.sm\\:order-none.sm\\:w-auto", text: "Exposed"

    get party_path(@party)
    assert_response :success
    assert_select "#character_#{@bram.id} header [role='status'][data-character-status]", text: "Exposed"
    assert_select "#list_row_character_#{@bram.id} [role='status'][data-character-status]", text: "Exposed"

    10.times { |i| @bram.pack.add_item!(name: "Pack #{i}", slot_position: i) }
    get character_path(@bram)
    assert_response :success
    assert_select "header #status_alert_character_#{@bram.id}[role='status'][data-character-status].order-last.w-full.sm\\:order-none.sm\\:w-auto", text: "Encumbered"

    get party_path(@party)
    assert_response :success
    assert_select "#character_#{@bram.id} header [role='status'][data-character-status]", text: "Encumbered"
    assert_select "#list_row_character_#{@bram.id} [role='status'][data-character-status]", text: "Encumbered"

    @bram.update!(body: 0)
    get character_path(@bram)
    assert_response :success
    assert_select "header #status_alert_character_#{@bram.id}[role='status'][data-character-status]", text: "Dead"

    get party_path(@party)
    assert_response :success
    assert_select "#character_#{@bram.id} header [role='status'][data-character-status]", text: "Dead"
    assert_select "#list_row_character_#{@bram.id} [role='status'][data-character-status]", text: "Dead"
  end

  test "creating, viewing, equipping, and editing dual protection items updates both Armor and Buffer" do
    post container_items_path(@bram.pack), params: {
      item: {
        name: "Onizuka Deepdive Netsuit",
        description: "Full-body tactical netsuit.",
        slot_position: 0,
        petty: "0",
        bulky: "0",
        item_category: "protection",
        armor_option: "1",
        buffer_option: "1"
      }
    }
    assert_redirected_to party_path(@party)

    netsuit = @bram.pack.item_at(0)
    assert netsuit.armor?
    assert netsuit.buffer?

    get party_path(@party)
    assert_response :success
    assert_select "#card_item_#{netsuit.id} span[title='1 Armor']", text: "1 Armor"
    assert_select "#card_item_#{netsuit.id} span[title='1 Buffer']", text: "1 Buffer"

    get item_path(netsuit), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "span", text: "1 Armor"
    assert_select "span", text: "1 Buffer"

    patch item_equipping_path(netsuit), params: { equipped: true }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_equal 1, @bram.reload.armor
    assert_equal 1, @bram.buffer

    get edit_item_path(netsuit), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "input[type='checkbox'][name='protection_types[]'][value='armor'][checked]"
    assert_select "input[type='checkbox'][name='protection_types[]'][value='buffer'][checked]"
    assert_select "input[type='hidden'][name='item[armor_option]'][value='1']"
    assert_select "input[type='hidden'][name='item[buffer_option]'][value='1']"

    patch item_path(netsuit), params: {
      item: {
        name: "Onizuka Deepdive Netsuit",
        item_category: "protection",
        armor_option: "1",
        buffer_option: ""
      }
    }
    assert_redirected_to party_path(@party)
    assert netsuit.reload.armor?
    assert_not netsuit.buffer?
    assert_equal 1, @bram.reload.armor
    assert_equal 0, @bram.buffer
  end
end
