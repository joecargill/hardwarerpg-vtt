require "test_helper"

class RecoveryRollsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bram = characters(:bram)
  end

  test "recoveries controller automatically calculates and reports both wound and strain results in turbo frame" do
    sign_in_as(@alice)
    @bram.update!(stamina_max: 1, stamina: 1, control_base: 18, control_max: 18, control: 18)
    @bram.add_condition!(:wound, value: 3, source: "gunshot")
    @bram.add_condition!(:strain, value: 4)

    post character_recovery_path(@bram),
         params: { mode: "extended", treatment: "home", duration: 5, unit: "weeks" },
         headers: { "Turbo-Frame" => "item_editor_frame" }

    assert_response :success
    assert_select "h2", "Recovery Results"
    assert_select "span", "Wound · Minor"
    assert_select "span", "Strain · Serious"
    assert_select "p", /Roll 1d6; if the total is higher than your Max Stamina, take the new result\./
    assert_select "p", /Roll 3d6; if the total is higher than your Base CTL, increase it by 1 \(max 18\)\./
    assert_select "p", /Rolled \d+ vs Max Stamina 1\./
    assert_select "p", /Base CTL is already 18\./
    assert_select "strong", text: /Max Stamina increased to \d+\.|No increase\./
    assert_select "strong", text: "Already at maximum (18)."
    assert_select "span", text: /Check roll/, count: 0
    assert_select "button", text: "Done"
    assert_select "button", text: /Resolve Later|Dismiss|Skip/, count: 0
  end

  test "superficial-only completion renders Recovery Complete summary in turbo frame" do
    sign_in_as(@alice)
    @bram.add_condition!(:wound, value: 1, source: "gunshot")

    post character_recovery_path(@bram),
         params: { mode: "extended", treatment: "home", duration: 1, unit: "weeks" },
         headers: { "Turbo-Frame" => "item_editor_frame" }

    assert_response :success
    assert_select "h2", "Recovery Complete"
    assert_select "p", /Superficial, Severity 1/
  end

  test "non-turbo recovery redirects with improvement notice" do
    sign_in_as(@alice)
    @bram.update!(stamina_max: 1, stamina: 1)
    @bram.add_condition!(:wound, value: 3, source: "gunshot")

    post character_recovery_path(@bram),
         params: { mode: "extended", treatment: "home", duration: 3, unit: "weeks" }

    assert_redirected_to character_path(@bram)
    assert_match(/Recovered 1 Wound/, flash[:notice])
    assert_match(/Max Stamina/, flash[:notice])
  end
end
