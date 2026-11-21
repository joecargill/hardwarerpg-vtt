require "test_helper"

class InventoryFlowTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as(users(:alice))
    @party = parties(:iron_lanterns)
    @bram = characters(:bram)
    @wagon = containers(:wagon)
  end

  test "viewing party inventory shows characters, containers, gold, and trash" do
    get party_path(@party)
    assert_response :success
    assert_select "h1", "The Iron Lanterns"
    assert_select "h3", "Bram"
    assert_select "h3", "Wagon"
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
          params: { container_id: @wagon.id, slot_position: 3, petty: false },
          as: :json

    assert_response :ok
    assert_equal @wagon, item.reload.container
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

  test "updating character and party gold" do
    patch character_gold_path(@bram), params: { delta: 5 }
    assert_equal 30, @bram.reload.gold

    patch party_gold_path(@party), params: { gold: 350 }
    assert_equal 350, @party.reload.gold
  end

  test "creating party container from preset and custom" do
    assert_difference -> { @party.containers.count }, 2 do
      post party_containers_path(@party), params: { preset: "vault" }
      post party_containers_path(@party), params: { container: { name: "Rowboat", capacity: 12 } }
    end

    assert_equal 30, @party.containers.find_by!(name: "Vault").capacity
    assert_equal 12, @party.containers.find_by!(name: "Rowboat").capacity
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

  test "viewing standalone character sheet shows stats, hp, party link, and inventory" do
    get character_path(@bram)
    assert_response :success
    assert_select "h1", "Bram"
    assert_select "a[href=?]", party_path(@party)
    assert_select "#strength_character_#{@bram.id}"
    assert_select "#hp_character_#{@bram.id}"
  end

  test "adjusting character stats via PATCH" do
    patch character_stat_path(@bram, :strength), params: { delta: -1 }
    assert_redirected_to character_path(@bram)
    assert_equal 13, @bram.reload.strength
  end

  test "adding, updating, and removing wound and strain via RESTful conditions resource" do
    assert_difference -> { @bram.pack.items.active.wounds.count }, 1 do
      post character_conditions_path(@bram), params: { kind: "wound" }
    end
    assert_redirected_to character_path(@bram)

    assert_difference -> { @bram.pack.items.active.strains.count }, 1 do
      post character_conditions_path(@bram), params: { kind: "strain" }
    end
    assert_redirected_to character_path(@bram)

    wound = @bram.pack.items.active.wounds.first!
    strain = @bram.pack.items.active.strains.first!
    assert_equal 1, wound.condition_value
    assert_equal 1, strain.condition_value

    patch character_condition_path(@bram, strain), params: { condition_value: 9 }
    assert_redirected_to character_path(@bram)
    assert_equal 9, strain.reload.condition_value

    patch character_condition_path(@bram, strain), params: { condition_value: 15 }
    assert_redirected_to character_path(@bram)
    assert_equal 9, strain.reload.condition_value

    get character_path(@bram)
    assert_response :success
    assert_select "span", text: "Wound (1)"
    assert_select "span", text: "Strain (9)"

    assert_difference -> { @bram.pack.items.active.conditions.count }, -2 do
      delete character_condition_path(@bram, wound)
      delete character_condition_path(@bram, strain)
    end
    assert_redirected_to character_path(@bram)
  end

  test "opening expanded item creation modal prefills name, omits bulky checkbox on inline create, and omits tags for petty" do
    get party_path(@party)
    assert_response :success
    assert_select "[data-inline-slot-target='form'] input[name='item[bulky]']", count: 0
    assert_select "[data-inline-slot-target='form'] button[data-action='click->inline-slot#openDetails']"

    get new_container_item_path(@bram.pack), params: { slot_position: 3, name: "Carbine" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame"
    assert_select "input[name='item[name]'][value='Carbine']"
    assert_select "textarea[name='item[description]']"
    assert_select "input[type='radio'][name='item[item_category]']", count: 4
    assert_select "input[type='radio'][name='item[die_sides]']", count: 5
    assert_select "input[type='radio'][name='item[armor_option]']", count: 6
    assert_select "input[name='item[tag_names][]'][value='autofire']"
    assert_select "span", text: "Bulky"
    assert_select "span", text: "Bulky (2 slots)", count: 0

    get new_container_item_path(@bram.pack), params: { petty: "1", name: "Charm" }
    assert_response :success
    assert_select "input[name='item[name]'][value='Charm']"
    assert_select "input[name='item[tag_names][]']", count: 0
  end

  test "creating, viewing, and editing items across categories and description via modal workflow" do
    assert_difference -> { @bram.pack.items.active.count }, 1 do
      post container_items_path(@bram.pack), params: {
        item: {
          name: "Powered Armor",
          description: "Reinforced alloy suit.",
          slot_position: 0,
          petty: false,
          bulky: "1",
          item_category: "armor",
          armor_option: "2",
          tag_names: [ "", "slow" ]
        }
      }
    end
    assert_redirected_to party_path(@party)

    armor = @bram.pack.item_at(0)
    assert_equal "Powered Armor", armor.name
    assert_equal "Reinforced alloy suit.", armor.description
    assert armor.bulky?
    assert_equal "armor", armor.item_category
    assert_equal "2", armor.armor_option
    assert_equal %w[ slow ], armor.tag_names

    @bram.pack.add_item!(name: "Shield", slot_position: 2, armor_option: "+1")
    assert_equal 3, @bram.armor

    # View modal shows description and Edit link in header without bottom Close footer
    get item_path(armor)
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "header a[href='#{edit_item_path(armor)}'][data-turbo-frame='item_editor_frame']", text: /Edit/
      assert_select "header button[aria-label='Close']"
      assert_select "h2", text: "Powered Armor"
      assert_select "p", text: "Reinforced alloy suit."
      assert_select "footer", count: 0
      assert_select "button", text: "Close", count: 0
    end

    get edit_item_path(armor)
    assert_response :success
    assert_select "turbo-frame#item_editor_frame"
    assert_select "input[type='radio'][name='item[item_category]'][value='armor'][checked]"
    assert_select "input[name='item[tag_names][]'][value='slow'][checked]"

    # Switch category from Armor -> Consumable
    patch item_path(armor), params: {
      item: {
        name: "Medkit",
        description: "Restores 1d6 HP.",
        bulky: "0",
        item_category: "consumable",
        uses: "",
        uses_max: "3",
        tag_names: [ "" ]
      }
    }
    assert_redirected_to party_path(@party)

    armor.reload
    assert_equal "Medkit", armor.name
    assert_equal "Restores 1d6 HP.", armor.description
    assert_not armor.bulky?
    assert_equal "consumable", armor.item_category
    assert_nil armor.armor_option
    assert_equal 3, armor.uses
    assert_equal 3, armor.uses_max
    assert_equal [], armor.tag_names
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

  test "party view hides armor total and descriptions while showing view links and item traits" do
    chainmail = @bram.pack.add_item!(
      name: "Chainmail",
      slot_position: 0,
      bulky: true,
      armor_option: "2",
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
    assert_select "span", text: "3/3", count: 0
    assert_select "span.italic", text: "autofire"
    assert_select "span.italic", text: "precise"
    assert_equal 3, torch.uses

    get character_path(@bram)
    assert_response :success
    assert_select "#armor_character_#{@bram.id}", text: /2/
    assert_select "a[href='#{item_path(chainmail)}'][data-turbo-frame='item_editor_frame']"
    assert_select "a[href='#{edit_item_path(chainmail)}']", count: 0
    assert_select "form[action='#{item_uses_path(torch)}']", count: 0
    assert_select "span", text: "3 uses"

    get characters_path
    assert_response :success
    assert_select "dd", text: "2 / 3"
  end

  test "inventory items, petty items, and conditions render inline two-step delete confirmation" do
    sword = @bram.pack.add_item!(name: "Longsword", slot_position: 0)
    halberd = @bram.pack.add_item!(name: "Halberd", slot_position: 2, bulky: true)
    coin = @bram.pack.add_item!(name: "Coin", petty: true)
    wound = @bram.add_condition!(:wound)

    get party_path(@party)
    assert_response :success

    [ sword, coin ].each do |item|
      assert_select "#card_item_#{item.id}[data-controller~='inline-confirm']" do
        assert_select "button[data-action='click->inline-confirm#arm'][aria-label='Trash #{item.name}']"
        assert_select "[data-inline-confirm-target='confirm'].hidden" do
          assert_select "[data-inline-confirm-buttons]:not([class*='calc((100%-0.5rem)/2)'])"
          assert_select "button[data-action='click->inline-confirm#cancel']", text: "Cancel"
          assert_select "form[action='#{item_trashing_path(item)}'] button", text: "Delete"
        end
      end
    end

    assert_select "#card_item_#{halberd.id}[data-controller~='inline-confirm']" do
      assert_select "button[data-action='click->inline-confirm#arm'][aria-label='Trash #{halberd.name}']"
      assert_select "[data-inline-confirm-target='confirm'].hidden" do
        assert_select "[data-inline-confirm-buttons][class*='sm:w-[calc((100%-0.5rem)/2)]']" do
          assert_select "button[data-action='click->inline-confirm#cancel']", text: "Cancel"
          assert_select "form[action='#{item_trashing_path(halberd)}'] button", text: "Delete"
        end
      end
    end

    assert_select "#edit_item_#{wound.id}[data-controller~='inline-confirm']" do
      assert_select "button[data-action='click->inline-confirm#arm'][aria-label='Remove #{wound.display_name}']"
      assert_select "[data-inline-confirm-target='confirm'].hidden" do
        assert_select "button[data-action='click->inline-confirm#cancel']", text: "Cancel"
        assert_select "form[action='#{character_condition_path(@bram, wound)}'] button", text: "Delete"
      end
    end
  end

  test "items open view modal on click and expose dedicated move handle buttons across party and character views" do
    sword = @bram.pack.add_item!(name: "Longsword", slot_position: 0)
    coin = @bram.pack.add_item!(name: "Coin", petty: true)
    wound = @bram.add_condition!(:wound)
    vial = items(:trashed_vial)

    get party_path(@party)
    assert_response :success

    [ sword, coin, vial ].each do |item|
      assert_select "[data-item-id='#{item.id}'][data-action='click->inventory-move#openView']" do
        assert_select "a[href='#{item_path(item)}'][data-turbo-frame='item_editor_frame']", text: item.name
        assert_select "button[aria-label='Move #{item.name}'][data-action*='inventory-move#handlePointerDown'][data-action*='inventory-move#handleMoveClick']"
      end
    end

    assert_select "[data-item-id='#{wound.id}']" do
      assert_select "button[aria-label='Move #{wound.display_name}'][data-action*='inventory-move#handlePointerDown'][data-action*='inventory-move#handleMoveClick']"
    end

    get character_path(@bram)
    assert_response :success

    [ sword, coin ].each do |item|
      assert_select "[data-item-id='#{item.id}'][data-action='click->inventory-move#openView']" do
        assert_select "a[href='#{item_path(item)}'][data-turbo-frame='item_editor_frame']", text: item.name
        assert_select "button[aria-label='Move #{item.name}'][data-action*='inventory-move#handlePointerDown'][data-action*='inventory-move#handleMoveClick']"
      end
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
        assert_equal %w[ autofire precise slow blast ], elements.map { |el| el.text.strip }
      end
      assert_select "[data-tag-overflow-target='tag']", count: 5 do |elements|
        assert_equal [ "d8", "autofire", "precise", "slow", "blast" ], elements.map { |el| el["data-tag-label"] }
      end
      assert_select "[data-tag-overflow-target='more'][data-overflow-hidden='true']", count: 1
    end

    assert_select "#card_item_#{armor.id} [data-controller='tag-overflow'] [data-tag-overflow-target='tag']" do |elements|
      assert_equal [ "2 Armor", "slow" ], elements.map { |el| el["data-tag-label"] }
    end

    assert_select "#card_item_#{consumable.id} [data-controller='tag-overflow'] [data-tag-overflow-target='tag']" do |elements|
      assert_equal [ "3 uses", "blast" ], elements.map { |el| el["data-tag-label"] }
    end

    get item_path(weapon), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    %w[ autofire precise slow blast ].each do |tag|
      assert_select "span.italic", text: tag
    end

    get edit_item_path(weapon), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    %w[ autofire precise slow blast ].each do |tag|
      assert_select "span.italic", text: tag
    end
  end
end
