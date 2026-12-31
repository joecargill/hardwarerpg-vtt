require "application_system_test_case"

class PettyTapMoveTest < ApplicationSystemTestCase
  setup do
    @alice = users(:alice)
    @party = parties(:iron_lanterns)
    @bram = characters(:bram)
  end

  test "tapping Petty Items during manual tap-to-move cancels move mode without moving or showing an error toast" do
    rope = @bram.pack.add_item!(name: "Hempen Rope", slot_position: 0, item_category: "gear")
    @bram.pack.add_item!(name: "Lucky Coin", petty: true, item_category: "gear")

    sign_in_as(@alice)
    visit party_path(@party)

    within("#character_#{@bram.id}") do
      assert_no_selector "[data-drop-kind='petty']"
      find("button[aria-label='Move #{rope.name}']").click
    end

    assert_selector "[data-moving='true']"
    assert_selector "[data-inventory-move-target='banner']", visible: true

    within("#character_#{@bram.id} [data-petty-list]") do
      find("a[aria-label='Add petty item']").click
    end

    assert_no_selector "[data-moving='true']"
    assert_no_selector ".toast-danger"
    assert_equal 0, rope.reload.slot_position
    assert_not rope.petty?
  end
end
