require "application_system_test_case"

class RecoveryRollsTest < ApplicationSystemTestCase
  setup do
    @user = users(:alice)
    @bram = characters(:bram)
  end

  test "recovery automatically calculates improvement rolls and reports conditions, rolls, and results without skip or resolve later" do
    @bram.update!(stamina_max: 1, stamina: 1, control_base: 18, control_max: 18, control: 18)
    @bram.add_condition!(:wound, value: 6, source: "gunshot")
    @bram.add_condition!(:strain, value: 4)

    sign_in_as(@user)
    visit character_path(@bram)

    click_link "Healing"
    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      find("label", text: /Recovery/).click
      find("label", text: /Weeks/).click
      find("input[name='duration']", visible: false)
      5.times { find("button[aria-label='Increase duration']").click }
      click_button "Apply"

      assert_selector "h2", text: "Recovery Results"
      assert_text "Wound · Major"
      assert_text "Severity 6"
      assert_text "Roll 2d6; if the total is higher than your Max Stamina, take the new result."
      assert_text(/Rolled \d+ vs Max Stamina 1\./)
      assert_selector "strong", text: /Max Stamina increased to \d+\./
      assert_text "Strain · Serious"
      assert_text "Severity 4"
      assert_text "Roll 3d6; if the total is higher than your Base CTL, increase it by 1 (max 18)."
      assert_text "Base CTL is already 18."
      assert_selector "strong", text: "Already at maximum (18)."
      assert_no_text "Check roll"
      assert_no_text "Resolve Later"
      assert_no_text "Dismiss"
      assert_no_text "Skip"
      click_button "Done"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    assert_no_selector "h2", text: /Pending Stat Improvement/
    assert_operator @bram.reload.stamina_max, :>, 1
  end
end
