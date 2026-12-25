require "test_helper"

class DeprivationFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @gm = users(:gm)
    @bram = characters(:bram)
  end

  test "owner toggles deprived on and off" do
    sign_in_as(@alice)

    post character_deprivation_path(@bram)
    assert_redirected_to character_path(@bram)
    assert @bram.reload.deprived?

    get character_path(@bram)
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram, :deprivation)} button[aria-pressed=true]"

    delete character_deprivation_path(@bram)
    assert_redirected_to character_path(@bram)
    assert_not @bram.reload.deprived?
  end

  test "deleting deprived redirects back to the referring character sheet" do
    sign_in_as(@alice)
    @bram.deprive!

    delete character_deprivation_path(@bram),
      headers: { "Referer" => character_url(@bram) }

    assert_redirected_to character_url(@bram)
    assert_response :see_other
    follow_redirect!
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram, :deprivation)} button[aria-pressed=false]"
    assert_not @bram.reload.deprived?
  end

  test "non-manager cannot toggle deprived" do
    sign_in_as(@bob)

    post character_deprivation_path(@bram)

    assert_response :see_other
    assert_not @bram.reload.deprived?
  end

  test "gm can toggle deprived" do
    sign_in_as(@gm)

    post character_deprivation_path(@bram)

    assert @bram.reload.deprived?
  end

  test "non-manager sees read-only badge and no toggle" do
    @bram.deprive!
    sign_in_as(@bob)

    get character_path(@bram)

    assert_response :success
    assert_select "button[aria-pressed]", count: 0
    assert_select "span[role=status]", text: "Deprived"
  end

  test "healing dialog and rest notice explain deprivation" do
    sign_in_as(@alice)
    @bram.update!(stamina: 1)
    @bram.deprive!

    get new_character_recovery_path(@bram)
    assert_response :success
    assert_match "Stamina, Attributes and Fatigue cannot be recovered", response.body

    post character_recovery_path(@bram), params: { mode: "short_rest" }
    assert_match "Deprived", flash[:notice]
    assert_equal 1, @bram.reload.stamina
  end
end
