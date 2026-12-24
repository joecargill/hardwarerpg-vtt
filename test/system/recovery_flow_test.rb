require "application_system_test_case"

class RecoveryFlowTest < ApplicationSystemTestCase
  setup do
    @user = users(:alice)
    @bram = characters(:bram)
  end

  test "managing fatigue via Healing Sleep and Wound recovery via Recovery Hospital" do
    @bram.update!(gold: 1000)
    wound = @bram.add_condition!(:wound, value: 3, source: "gunshot")

    sign_in_as(@user)
    visit character_path(@bram)

    2.times do |idx|
      within("##{dom_id(@bram)}") do
        find("a[aria-label='Add Condition']").click
      end
      assert_selector "dialog#item_editor_dialog[open]"
      within("dialog#item_editor_dialog") do
        assert_no_text "Severity"
        click_button "Add"
      end
      assert_no_selector "dialog#item_editor_dialog[open]"
      assert_selector "##{dom_id(@bram)} a", text: "Fatigue", count: idx + 1
    end

    click_link "Healing"
    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      assert_selector "h2", text: "Healing"
      assert_no_text "Wound (3)"
      assert_selector "input[type='submit'][disabled]"
      find("label", text: /Sleep/).click
      assert_no_text "Wound (3)"
      assert_equal 2, @bram.reload.fatigue_count
      click_button "Apply"
    end
    assert_no_selector "dialog#item_editor_dialog[open]"
    assert_equal 0, @bram.reload.fatigue_count

    click_link "Healing"
    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      assert_no_text "Wound (3)"
      find("label", text: /Recovery/).click
      assert_text "Wound (3)"
      assert_text "Home"
      assert_text "Hospital"
      assert_text "Rehab"
      find("label", text: /Hospital/).click
      find("button[aria-label='Increase duration']").click
      assert_text "400 creds"
      assert_text "1,000 → 600 creds"
      assert_text "1d left after rest"
      click_button "Apply"
    end
    assert_no_selector "dialog#item_editor_dialog[open]"
    assert_equal 14, wound.reload.recovery_progress
    assert_equal 600, @bram.reload.gold

    within("##{dom_id(@bram)}") do
      click_link "Wound (3)"
    end
    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      assert_text "14 / 21 pts"
      assert_text "1w at home · 1d in Hospital"
      find("button[aria-label='Close']").click
    end

    click_link "Healing"
    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      find("label", text: /Recovery/).click
      find("label", text: /Hospital/).click
      assert_text "Will fully recover"
      click_button "Apply"
      assert_selector "h2", text: "Recovery Results"
      assert_text "Wound · Minor"
      click_button "Done"
    end
    assert_no_selector "dialog#item_editor_dialog[open]"
    assert_not Item.exists?(wound.id)
    assert_equal 400, @bram.reload.gold
  end
end
