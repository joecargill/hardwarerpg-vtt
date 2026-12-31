require "test_helper"

class ItemMovesAndTrashFlowTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as(users(:alice))
    @party = parties(:iron_lanterns)
    @bram = characters(:bram)
    @car = containers(:car)
    @motorcycle = containers(:motorcycle)
    @vial = items(:trashed_vial)
  end

  test "item view shows full-width move above two-column delete and edit in the footer" do
    rope = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0)

    get item_path(rope), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "footer.modal-footer" do
      assert_select "a[href='#{edit_item_move_path(rope)}'][data-turbo-frame='item_editor_frame'][aria-label='Move #{rope.name}'].w-full svg"
      assert_select ".modal-footer-row" do
        assert_select "form[action='#{item_trashing_path(rope)}'] button.btn-danger-monochrome[aria-label='Remove #{rope.name}']", text: /Remove/ do
          assert_select "svg"
        end
        assert_select "a[href='#{edit_item_path(rope)}'][aria-label='Edit #{rope.name}'] svg"
      end
    end
  end

  test "move picker marks full containers as unselectable, omits current container, and uses Cancel/Confirm" do
    rope = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0)
    @motorcycle.add_item!(name: "Saddlebag", slot_position: 0)
    @motorcycle.add_item!(name: "Helmet", slot_position: 1)

    get edit_item_move_path(rope), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success

    assert_select "header button[aria-label='Close']"

    assert_select "form[action='#{item_move_path(rope)}'][method='post']" do
      assert_select "##{ActionView::RecordIdentifier.dom_id(@motorcycle, :move_destination)}" do
        assert_select "input[type='radio']", count: 0
        assert_select "[aria-disabled='true']", text: /Full/
      end

      assert_select "##{ActionView::RecordIdentifier.dom_id(@bram.pack, :move_destination)}", count: 0

      assert_select "##{ActionView::RecordIdentifier.dom_id(@car, :move_destination)}" do
        assert_select "input[type='radio'][name='container_id'][value='#{@car.id}'][required]"
      end

      assert_select "##{ActionView::RecordIdentifier.dom_id(@bram.installed_cyberware, :move_destination)}", count: 0

      assert_select "footer.modal-footer > .modal-footer-row" do
        assert_select "a[href='#{item_path(rope)}'][data-turbo-frame='item_editor_frame']", text: "Cancel"
        assert_select "input[type='submit'][value='Confirm']"
      end
    end
  end

  test "submitting move picker without container_id returns 422 with alert" do
    rope = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0)

    patch item_move_path(rope), params: {}, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /select a destination container/
  end

  test "move picker treats bulky items as needing two free slots" do
    halberd = @bram.pack.add_item!(name: "Halberd", slot_position: 0, bulky: true)
    @motorcycle.add_item!(name: "Helmet", slot_position: 0)

    destination = halberd.move_destinations.find { |d| d.container == @motorcycle }
    assert destination.full?
    assert_not destination.selectable?
  end

  test "move picker never lists installed cyberware even for cyberware items" do
    implant = @bram.pack.add_item!(name: "Optic Implant", slot_position: 0, item_category: "cyberware")

    containers = implant.move_destinations.map(&:container)
    assert_not_includes containers, @bram.installed_cyberware

    get edit_item_move_path(implant), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram.installed_cyberware, :move_destination)}", count: 0
    assert_select "h3", text: "Installed Cyberware", count: 0
  end

  test "installing cyberware via modal lists only character inventory and shared storage and enforces permissions" do
    own_implant = @bram.pack.add_item!(name: "Optic Implant", slot_position: 0, item_category: "cyberware")
    shared_implant = @car.add_item!(name: "Subdermal Armor", slot_position: 0, item_category: "cyberware", cyberware_subtypes: %w[ protection ], armor_option: "+1")
    other_implant = characters(:lyra).pack.add_item!(name: "Lyra Reflexes", slot_position: 0, item_category: "cyberware")

    # Owner can view install modal and install from own pack or shared storage
    get new_character_cyberware_installation_path(@bram), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "header p", text: "#{@bram.name} · 0 installed"
    assert_no_match(/\/\d+\s+installed/, response.body)
    assert_select "form[action='#{character_cyberware_installation_path(@bram)}']" do
      assert_select "input[type='checkbox'][name='item_ids[]']", count: 2
      assert_select "button[type='submit'][disabled]"
      assert_select "##{ActionView::RecordIdentifier.dom_id(own_implant, :install_option)}"
      assert_select "##{ActionView::RecordIdentifier.dom_id(shared_implant, :install_option)}"
      assert_select "##{ActionView::RecordIdentifier.dom_id(other_implant, :install_option)}", count: 0
    end

    post character_cyberware_installation_path(@bram), params: { item_id: shared_implant.id }
    assert_redirected_to character_path(@bram)
    assert_equal @bram.installed_cyberware, shared_implant.reload.container

    get new_character_cyberware_installation_path(@bram), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "header p", text: "#{@bram.name} · 1 installed"
    assert_no_match(/\/\d+\s+installed/, response.body)

    # Another player cannot install into Bram's cyberware
    sign_in_as(users(:bob))
    get character_path(@bram)
    assert_response :success
    assert_select "a[href='#{new_character_cyberware_installation_path(@bram)}']", count: 0
    assert_select "#installed_cyberware_character_#{@bram.id}[data-cyberware-manageable='false']"
    assert_select ".cyberware-install-overlay", count: 0

    post character_cyberware_installation_path(@bram), params: { item_id: own_implant.id }
    assert_redirected_to character_path(@bram)
    assert_equal @bram.pack, own_implant.reload.container

    # GM can install into any character's cyberware
    sign_in_as(users(:gm))
    post character_cyberware_installation_path(@bram), params: { item_id: own_implant.id }
    assert_redirected_to character_path(@bram)
    assert_equal @bram.installed_cyberware, own_implant.reload.container
  end

  test "installing multiple cyberware items via modal works atomically and validates selection and Max CTL" do
    @bram.update!(control_max: 2, control: 2)
    own_implant = @bram.pack.add_item!(name: "Optic Implant", slot_position: 0, item_category: "cyberware")
    shared_implant = @car.add_item!(name: "Subdermal Armor", slot_position: 0, item_category: "cyberware", cyberware_subtypes: %w[ protection ], armor_option: "+1")
    extra_implant = @bram.pack.add_item!(name: "Pain Editor", slot_position: 1, item_category: "cyberware")
    other_implant = characters(:lyra).pack.add_item!(name: "Lyra Reflexes", slot_position: 0, item_category: "cyberware")

    # Empty submission is rejected
    post character_cyberware_installation_path(@bram),
         params: { item_ids: [] },
         headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: "Please select at least one cyberware item to install."

    # Batch exceeding remaining Max CTL rolls back all items
    post character_cyberware_installation_path(@bram),
         params: { item_ids: [ own_implant.id, shared_implant.id, extra_implant.id ] },
         headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: "Can install at most 2 more cyberware before Max CTL reaches 0"
    assert_equal @bram.pack, own_implant.reload.container
    assert_equal @car, shared_implant.reload.container
    assert_equal @bram.pack, extra_implant.reload.container

    # Batch containing an inaccessible item rolls back all items
    post character_cyberware_installation_path(@bram),
         params: { item_ids: [ own_implant.id, other_implant.id ] },
         headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: "One or more selected cyberware items are no longer available."
    assert_equal @bram.pack, own_implant.reload.container
    assert_equal characters(:lyra).pack, other_implant.reload.container

    # Valid multi-select batch installs all selected items at once
    post character_cyberware_installation_path(@bram),
         params: { item_ids: [ own_implant.id, shared_implant.id ] }
    assert_redirected_to character_path(@bram)
    assert_equal @bram.installed_cyberware, own_implant.reload.container
    assert_equal @bram.installed_cyberware, shared_implant.reload.container
    assert_equal @bram.pack, extra_implant.reload.container
    assert_equal 0, @bram.reload.max_stat("control")
  end

  test "move-mode cyberware drop into installed cyberware is restricted to owner or GM from own pack" do
    own_implant = @bram.pack.add_item!(name: "Optic Implant", slot_position: 0, item_category: "cyberware")
    shared_implant = @car.add_item!(name: "Shared Implant", slot_position: 0, item_category: "cyberware")

    # Non-owner player cannot move into Bram's installed cyberware
    sign_in_as(users(:bob))
    patch item_move_path(own_implant), params: { container_id: @bram.installed_cyberware.id }, as: :json
    assert_response :unprocessable_entity
    assert_equal @bram.pack, own_implant.reload.container

    # Owner cannot move-mode drop from shared storage into installed cyberware
    sign_in_as(users(:alice))
    patch item_move_path(shared_implant), params: { container_id: @bram.installed_cyberware.id }, as: :json
    assert_response :unprocessable_entity
    assert_equal @car, shared_implant.reload.container

    # Owner can move-mode drop from own pack into installed cyberware
    get character_path(@bram)
    assert_response :success
    assert_select "[data-item-id='#{own_implant.id}'][data-item-cyberware='true']"

    patch item_move_path(own_implant), params: { container_id: @bram.installed_cyberware.id }, as: :json
    assert_response :success
    assert_equal @bram.installed_cyberware, own_implant.reload.container
  end

  test "installing cyberware beyond internal capacity fails without exposing limit, slots, or capacity" do
    @bram.update!(control_max: Container::CYBERWARE_CAPACITY + 1, control: Container::CYBERWARE_CAPACITY + 1)
    Container::CYBERWARE_CAPACITY.times do |slot|
      @bram.installed_cyberware.add_item!(
        name: "Implant #{slot}",
        item_category: "cyberware"
      )
    end
    extra_implant = @bram.pack.add_item!(
      name: "Extra Implant",
      slot_position: 0,
      item_category: "cyberware"
    )

    post character_cyberware_installation_path(@bram),
         params: { item_id: extra_implant.id },
         headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: "Could not install cyberware"
    assert_no_match(/\b(30|slots?|full|space)\b/i, css_select("[role='alert']").text)

    patch item_move_path(extra_implant),
          params: { container_id: @bram.installed_cyberware.id },
          as: :json
    assert_response :unprocessable_entity
    assert_equal "Could not install cyberware", response.parsed_body["error"]

    post container_items_path(@bram.installed_cyberware),
         params: { item: { name: "Direct Implant", item_category: "cyberware" } },
         headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: "Could not install cyberware"
    assert_no_match(/\b(30|slots?|full|space)\b/i, css_select("[role='alert']").text)

    post container_items_path(@bram.installed_cyberware),
         params: { item: { name: "Out of Range Implant", slot_position: Container::CYBERWARE_CAPACITY, item_category: "cyberware" } },
         headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: "Could not install cyberware"
    assert_no_match(/\b(30|slots?|full|space)\b/i, css_select("[role='alert']").text)
  end

  test "cannot install cyberware via modal, move, or direct creation when Max CTL is 0" do
    @bram.control_max.times do |slot|
      @bram.installed_cyberware.add_item!(
        name: "Implant #{slot}",
        item_category: "cyberware"
      )
    end
    extra_implant = @bram.pack.add_item!(
      name: "Extra Implant",
      slot_position: 0,
      item_category: "cyberware"
    )

    get new_character_cyberware_installation_path(@bram),
        headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "[role='alert']", text: "Cannot install cyberware when Max CTL is 0."
    assert_select "button[type='submit'][disabled]"

    post character_cyberware_installation_path(@bram),
         params: { item_id: extra_implant.id },
         headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: "Cannot install cyberware when Max CTL is 0"

    patch item_move_path(extra_implant),
          params: { container_id: @bram.installed_cyberware.id },
          as: :json
    assert_response :unprocessable_entity
    assert_equal "Cannot install cyberware when Max CTL is 0", response.parsed_body["error"]

    post container_items_path(@bram.installed_cyberware),
         params: { item: { name: "Direct Implant", item_category: "cyberware" } },
         headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /Cannot install cyberware when Max CTL is 0/

    # Chrome Compressor (-3 CTL offset) can still be installed when Max CTL is 0
    compressor = @bram.pack.add_catalog_item!("chrome-compressor", slot_position: 1)
    get new_character_cyberware_installation_path(@bram),
        headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "input#install_cyberware_item_#{compressor.id}"

    post character_cyberware_installation_path(@bram),
         params: { item_ids: [ compressor.id ] }
    assert_redirected_to character_path(@bram)
    assert_equal @bram.installed_cyberware, compressor.reload.container
    assert_equal 3, @bram.reload.max_stat("control")
  end

  test "cosmetic cyberware can be installed, moved, created, and restored when Max CTL is 0" do
    @bram.update!(control_max: 1, control: 1)
    @bram.installed_cyberware.add_item!(name: "Smartlink", item_category: "cyberware")
    assert_equal 0, @bram.reload.max_stat("control")

    standard = @bram.pack.add_item!(name: "Standard Optic", slot_position: 0, item_category: "cyberware")
    cosmetic = @bram.pack.add_catalog_item!("synthetic-skin", slot_position: 1)

    get new_character_cyberware_installation_path(@bram),
        headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "input#install_cyberware_item_#{cosmetic.id}"

    # Modal submit installs cosmetic cyberware at Max CTL 0
    post character_cyberware_installation_path(@bram),
         params: { item_ids: [ cosmetic.id ] }
    assert_redirected_to character_path(@bram)
    assert_equal @bram.installed_cyberware, cosmetic.reload.container
    assert_equal 0, @bram.reload.max_stat("control")

    # Direct creation in Installed Cyberware works for cosmetic cyberware at Max CTL 0
    post container_items_path(@bram.installed_cyberware),
         params: { item: { name: "Glamour Hair", item_category: "cyberware", cyberware_subtypes: %w[ cosmetic ] } }
    assert_redirected_to party_path(@party)
    assert @bram.installed_cyberware.items.active.exists?(name: "Glamour Hair", cyberware_cosmetic: true, cyberware_ctl_cost: 0)

    # Standard cyberware remains blocked
    patch item_move_path(standard), params: { container_id: @bram.installed_cyberware.id }, as: :json
    assert_response :unprocessable_entity
  end

  test "uninstalling cyberware replaces move button, lists only owner pack and shared storage, and enforces permissions" do
    implant = @bram.installed_cyberware.add_item!(name: "Smartlink", item_category: "cyberware")

    get character_path(@bram)
    assert_response :success
    assert_select "#installed_cyberware_character_#{@bram.id}[data-cyberware-manageable='true'][data-owner-pack-id='#{@bram.pack.id}']" do
      assert_select ".cyberware-drop-contents"
      assert_select ".cyberware-install-overlay svg"
      assert_select "a[href='#{new_character_cyberware_installation_path(@bram)}'] svg"
      assert_select "#card_item_#{implant.id} button.item-move-handle", count: 0
    end

    # Item view shows Uninstall button instead of Move button
    get item_path(implant), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "footer a[href='#{new_item_uninstall_path(implant)}'][aria-label='Uninstall #{implant.name}'] svg"
    assert_select "footer a[href='#{edit_item_move_path(implant)}']", count: 0

    # Standard move endpoint rejects installed cyberware
    patch item_move_path(implant), params: { container_id: @bram.pack.id }, as: :json
    assert_response :unprocessable_entity
    assert_equal @bram.installed_cyberware, implant.reload.container

    # Uninstall modal lists only Bram's pack and shared storage (never other characters' packs or cyberware containers)
    get new_item_uninstall_path(implant), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "form[action='#{item_uninstall_path(implant)}']" do
      assert_select "##{ActionView::RecordIdentifier.dom_id(@bram.pack, :uninstall_destination)}"
      assert_select "##{ActionView::RecordIdentifier.dom_id(@car, :uninstall_destination)}"
      assert_select "##{ActionView::RecordIdentifier.dom_id(characters(:lyra).pack, :uninstall_destination)}", count: 0
      assert_select "##{ActionView::RecordIdentifier.dom_id(@bram.installed_cyberware, :uninstall_destination)}", count: 0
    end

    # Another player cannot view uninstall button or uninstall Bram's cyberware
    sign_in_as(users(:bob))
    get item_path(implant), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "footer a[href='#{new_item_uninstall_path(implant)}']", count: 0

    post item_uninstall_path(implant), params: { container_id: @bram.pack.id }
    assert_redirected_to character_path(@bram)
    assert_equal @bram.installed_cyberware, implant.reload.container

    # Owner can uninstall to shared storage or own pack
    sign_in_as(users(:alice))
    post item_uninstall_path(implant), params: { container_id: @car.id }
    assert_redirected_to character_path(@bram)
    assert_equal @car, implant.reload.container
  end

  test "submitting the move picker moves the item into the chosen container" do
    rope = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0)

    patch item_move_path(rope), params: { container_id: @car.id }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :see_other
    assert_equal @car, rope.reload.container
    assert_not_nil rope.slot_position
  end

  test "moving into a full container re-renders the picker with an error" do
    rope = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0)
    @motorcycle.add_item!(name: "Saddlebag", slot_position: 0)
    @motorcycle.add_item!(name: "Helmet", slot_position: 1)

    patch item_move_path(rope), params: { container_id: @motorcycle.id }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /Not enough space/
    assert_equal @bram.pack, rope.reload.container
  end

  test "trashed item view has Restore link to move picker but no edit or delete" do
    get item_path(@vial), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success

    assert_select ".modal-dialog"
    assert_select ".modal-dialog.modal-dialog-auto", count: 0
    assert_select "footer .modal-footer-row" do
      assert_select "> a[href='#{party_trash_path(@party)}'][data-turbo-frame='item_editor_frame']", text: "Cancel"
      assert_select "> a[href='#{edit_item_move_path(@vial)}'][data-turbo-frame='item_editor_frame']", text: "Take"
    end
    assert_select "a[href='#{edit_item_path(@vial)}']", count: 0
    assert_select "button[aria-label='Remove #{@vial.name}']", count: 0

    rope = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0)
    get item_path(rope), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select ".modal-dialog.modal-dialog-auto"
  end

  test "trashed items cannot be edited or individually deleted" do
    get edit_item_path(@vial)
    assert_redirected_to party_path(@party)

    patch item_path(@vial), params: { item: { name: "Fixed Vial" } }
    assert_equal "Cracked Vial", @vial.reload.name

    assert_no_difference -> { Item.count } do
      delete item_path(@vial)
    end
  end

  test "trashed items can be moved out of the trash via the picker" do
    get edit_item_move_path(@vial), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "h2", text: "Take #{@vial.name}"
    assert_select "header p", text: "from Trash"
    assert_select "footer a[href='#{party_trash_path(@party)}'][data-turbo-frame='item_editor_frame']", text: "Cancel"
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram.pack, :move_destination)} input[type='radio'][name='container_id'][value='#{@bram.pack.id}']"

    patch item_move_path(@vial), params: { container_id: @car.id }
    assert_not @vial.reload.trashed?
    assert_equal @car, @vial.container
  end

  test "move picker lists Party and Shared Storage alphabetically without Pack suffix" do
    rope = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0)

    get edit_item_move_path(rope), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success

    assert_select "h3", text: "Party"
    assert_select "h3", text: "Storage"

    character_names = css_select("section:has(h3:contains('Party')) li span.font-medium").map(&:text)
    assert_equal character_names.sort_by(&:downcase), character_names
    assert character_names.none? { |n| n.include?("Pack") }

    storage_names = css_select("section:has(h3:contains('Storage')) li span.font-medium").map(&:text)
    assert_equal storage_names.sort_by(&:downcase), storage_names
  end

  test "move banner shows item name below Moving with Cancel button" do
    get party_path(@party)
    assert_response :success
    assert_select "[data-inventory-move-target='banner']" do
      assert_select "span.kicker.block", text: "Moving"
      assert_select "span[data-inventory-move-target='bannerName'].block"
      assert_select "button[data-action='click->inventory-move#cancelMove'][aria-label='Cancel move'].btn-ghost.btn-icon-lg svg"
    end
  end

  test "trash is opened via a button modal instead of inline on party view and lists items without tags or delete buttons" do
    @vial.update_columns(die_sides: 8)

    get party_path(@party)
    assert_response :success
    assert_select "#party_trash", count: 0
    assert_select "a[href='#{party_trash_path(@party)}'][data-turbo-frame='item_editor_frame']", text: /Trash \(1\)/

    get party_trash_path(@party), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "#party_trash" do
      assert_select "[data-item-id='#{@vial.id}']" do
        assert_select "a[href='#{item_path(@vial)}'][data-turbo-frame='item_editor_frame']" do
          assert_select "p", text: @vial.name
          assert_select "p", text: /from/
        end
        assert_select "span", text: /d8/, count: 0
      end
      assert_select "form[action='#{item_path(@vial)}']", count: 0
      assert_select "form[action='#{party_trash_path(@party)}']", count: 0
    end
  end

  test "GM can empty the trash from the trash modal with full-width button and confirmation" do
    sign_in_as(users(:gm))
    rope = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0)
    rope.trash!

    get party_trash_path(@party), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "#party_trash form.w-full[action='#{party_trash_path(@party)}'][data-turbo-confirm] button.w-full", text: "Empty trash"

    assert_difference -> { @party.items.trashed.count }, -2 do
      delete party_trash_path(@party)
    end
    assert_redirected_to party_path(@party)
    assert_equal 0, @party.items.trashed.count
  end

  test "players cannot empty the trash" do
    assert_no_difference -> { @party.items.trashed.count } do
      delete party_trash_path(@party)
    end
    assert_redirected_to party_path(@party)
  end

  test "non-installed cyberware shows an Install tag in containers" do
    implant = @bram.pack.add_item!(name: "Optic Implant", slot_position: 0, item_category: "cyberware")

    get party_path(@party)
    assert_select "#card_item_#{implant.id} span[title='Install']", text: "Install"
  end

  test "character view trash restores directly into current character inventory, while party view filters move destinations and shows character name as source" do
    # Source label for pack and installed cyberware is just character name; shared storage is container name
    pack_item = @bram.pack.add_item!(name: "Flashlight", slot_position: 0)
    pack_item.trash!
    assert_equal "Bram", pack_item.source_label

    installed_implant = @bram.installed_cyberware.add_item!(name: "Smartlink", item_category: "cyberware")
    installed_implant.trash!
    assert_equal "Bram", installed_implant.source_label

    car_item = @car.add_item!(name: "Wrench", slot_position: 0)
    car_item.trash!
    assert_equal "Car", car_item.source_label

    get party_trash_path(@party, character_id: @bram.id), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "a[href='#{item_path(car_item, character_id: @bram.id)}'] p", text: "from Car"
    assert_select "a[href='#{item_path(pack_item, character_id: @bram.id)}'] p", text: "from Bram"

    # Character view trashed item shows only Take item button (no move link), and restores into @bram.pack
    get item_path(car_item, character_id: @bram.id), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "footer a[href='#{party_trash_path(@party, character_id: @bram.id)}'][data-turbo-frame='item_editor_frame']", text: "Cancel"
    assert_select "footer button", text: "Take"
    assert_select "footer a[href='#{edit_item_move_path(car_item)}']", count: 0

    delete item_trashing_path(car_item), params: { character_id: @bram.id }
    assert_redirected_to character_path(@bram)
    assert car_item.reload.active?
    assert_equal @bram.pack, car_item.container

    # Party view trashed item move picker lists only Alice's character + shared storage (not Lyra or Pip)
    get edit_item_move_path(@vial), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "h2", text: "Take #{@vial.name}"
    assert_select "header p", text: "from Trash"
    assert_select "footer a[href='#{party_trash_path(@party)}'][data-turbo-frame='item_editor_frame']", text: "Cancel"
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram.pack, :move_destination)}"
    assert_select "##{ActionView::RecordIdentifier.dom_id(@car, :move_destination)}"
    assert_select "##{ActionView::RecordIdentifier.dom_id(characters(:lyra).pack, :move_destination)}", count: 0
    assert_select "##{ActionView::RecordIdentifier.dom_id(characters(:pip).pack, :move_destination)}", count: 0

    patch item_move_path(@vial), params: { container_id: characters(:lyra).pack.id }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert @vial.reload.trashed?

    # GM sees all characters in party view trashed item move picker
    sign_in_as(users(:gm))
    get edit_item_move_path(@vial), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "h2", text: "Take #{@vial.name}"
    assert_select "header p", text: "from Trash"
    assert_select "footer a[href='#{party_trash_path(@party)}'][data-turbo-frame='item_editor_frame']", text: "Cancel"
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram.pack, :move_destination)}"
    assert_select "##{ActionView::RecordIdentifier.dom_id(characters(:lyra).pack, :move_destination)}"
    assert_select "##{ActionView::RecordIdentifier.dom_id(characters(:pip).pack, :move_destination)}"
    assert_select "##{ActionView::RecordIdentifier.dom_id(@car, :move_destination)}"
  end
end
