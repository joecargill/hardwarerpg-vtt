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

  test "item view shows centered large action buttons in the footer" do
    rope = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0)

    get item_path(rope), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "footer.sm\\:justify-center" do
      assert_select "a[href='#{edit_item_move_path(rope)}'][aria-label='Move #{rope.name}'][data-turbo-frame='item_editor_frame'].sm\\:h-24.sm\\:w-24 svg"
      assert_select "a[href='#{edit_item_path(rope)}'].sm\\:h-24.sm\\:w-24"
      assert_select "form[action='#{item_trashing_path(rope)}'] button[aria-label='Delete #{rope.name}'].sm\\:h-24.sm\\:w-24"
    end
  end

  test "move picker marks full and current containers as unselectable and uses Cancel/Confirm" do
    rope = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0)
    @motorcycle.add_item!(name: "Saddlebag", slot_position: 0)
    @motorcycle.add_item!(name: "Helmet", slot_position: 1)

    get edit_item_move_path(rope), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success

    assert_select "header a[href='#{item_path(rope)}']", count: 0
    assert_select "header button[aria-label='Close']"

    assert_select "form[action='#{item_move_path(rope)}'][method='post']" do
      assert_select "##{ActionView::RecordIdentifier.dom_id(@motorcycle, :move_destination)}" do
        assert_select "input[type='radio']", count: 0
        assert_select "[aria-disabled='true']", text: /Full/
      end

      assert_select "##{ActionView::RecordIdentifier.dom_id(@bram.pack, :move_destination)}" do
        assert_select "input[type='radio']", count: 0
        assert_select "[aria-disabled='true']", text: /Current/
      end

      assert_select "##{ActionView::RecordIdentifier.dom_id(@car, :move_destination)}" do
        assert_select "input[type='radio'][name='container_id'][value='#{@car.id}'][required]"
      end

      assert_select "##{ActionView::RecordIdentifier.dom_id(@bram.installed_cyberware, :move_destination)}", count: 0

      assert_select "footer.grid.grid-cols-2" do
        assert_select "button", text: "Cancel"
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

  test "move picker lists installed cyberware only for cyberware items" do
    implant = @bram.pack.add_item!(name: "Optic Implant", slot_position: 0, item_category: "cyberware", cyberware_subtypes: %w[ utility ])

    containers = implant.move_destinations.map(&:container)
    assert_includes containers, @bram.installed_cyberware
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

  test "trashed item view has restore and move but no edit or delete" do
    get item_path(@vial), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success

    assert_select "form[action='#{item_trashing_path(@vial)}'] button[aria-label='Restore #{@vial.name}']"
    assert_select "a[href='#{edit_item_move_path(@vial)}']"
    assert_select "a[href='#{edit_item_path(@vial)}']", count: 0
    assert_select "button[aria-label='Delete #{@vial.name}']", count: 0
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
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram.pack, :move_destination)} input[type='radio'][name='container_id'][value='#{@bram.pack.id}']"

    patch item_move_path(@vial), params: { container_id: @car.id }
    assert_not @vial.reload.trashed?
    assert_equal @car, @vial.container
  end

  test "move picker lists Characters and Shared Storage alphabetically without Pack suffix" do
    rope = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0)

    get edit_item_move_path(rope), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success

    assert_select "h3", text: "Characters"
    assert_select "h3", text: "Shared Storage"
    assert_select "h3", text: "Party Storage", count: 0

    character_names = css_select("section:has(h3:contains('Characters')) li span.font-medium").map(&:text)
    assert_equal character_names.sort_by(&:downcase), character_names
    assert character_names.none? { |n| n.include?("Pack") }

    storage_names = css_select("section:has(h3:contains('Shared Storage')) li span.font-medium").map(&:text)
    assert_equal storage_names.sort_by(&:downcase), storage_names
  end

  test "move banner shows updated copy and Move button" do
    get party_path(@party)
    assert_response :success
    assert_select "[data-inventory-move-target='banner']" do
      assert_select "p", text: "Select a container slot to move, or tap elsewhere to cancel."
      assert_select "button[data-action='click->inventory-move#openMoveDialog'][aria-label='Move to container']"
      assert_select "button[data-action='click->inventory-move#cancelMove'][aria-label='Cancel move']"
    end
  end

  test "trash container lists items without tags or delete buttons and puts restore beside view" do
    @vial.update_columns(die_sides: 8)

    get party_path(@party)
    assert_response :success

    assert_select "#party_trash" do
      assert_select "[data-item-id='#{@vial.id}']" do
        assert_select "span", text: /from/
        assert_select "span", text: /d8/, count: 0
        assert_select "[data-move-view-action]" do
          assert_select "a[href='#{item_path(@vial)}'][data-move-view-trigger]"
          assert_select "form[action='#{item_trashing_path(@vial)}'] button[aria-label='Restore #{@vial.name}']"
        end
      end
      assert_select "form[action='#{item_path(@vial)}']", count: 0
      assert_select "form[action='#{party_trash_path(@party)}']", count: 0
    end
  end

  test "GM can empty the trash from the party view with full-width mobile button and confirmation" do
    sign_in_as(users(:gm))
    rope = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0)
    rope.trash!

    get party_path(@party)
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

  test "non-installed cyberware shows a Cyberware tag in containers" do
    implant = @bram.pack.add_item!(name: "Optic Implant", slot_position: 0, item_category: "cyberware", cyberware_subtypes: %w[ utility ])

    get party_path(@party)
    assert_select "#card_item_#{implant.id} span[title='Cyberware']", text: "Cyberware"
  end
end
