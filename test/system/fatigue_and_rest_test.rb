require "application_system_test_case"

class FatigueAndRestTest < ApplicationSystemTestCase
  setup do
    @user = users(:alice)
    @bram = characters(:bram)
  end

  test "adding fatigue, inspecting and deleting individually, and clearing remaining fatigue via Rest" do
    sign_in_as(@user)
    visit character_path(@bram)

    assert_selector "button[disabled]", text: "Rest"

    within("##{dom_id(@bram)}") do
      find("button[aria-label='Add Fatigue']").click
    end
    assert_selector "##{dom_id(@bram)} a", text: "Fatigue"
    assert_no_selector "button[disabled]", text: "Rest"

    within("##{dom_id(@bram)}") do
      find("button[aria-label='Add Fatigue']").click
    end
    assert_selector "##{dom_id(@bram)} a", text: "Fatigue", count: 2
    assert_equal 2, @bram.reload.fatigue_count

    within("##{dom_id(@bram)}") do
      first("a", text: "Fatigue").click
    end

    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      assert_selector "h2", text: "Fatigue"
      find("button[aria-label='Delete Fatigue']").click
    end
    assert_no_selector "dialog#item_editor_dialog[open]"
    assert_equal 1, @bram.reload.fatigue_count

    click_button "Rest"
    assert_text "Cleared 1 Fatigue."
    assert_equal 0, @bram.reload.fatigue_count
    assert_selector "button[disabled]", text: "Rest"
  end
end
