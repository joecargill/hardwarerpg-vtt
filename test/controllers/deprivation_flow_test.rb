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
    assert_select "main button[aria-pressed]", count: 0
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

  test "stamina plus stepper is disabled with deprived title while minus remains enabled" do
    sign_in_as(@alice)
    @bram.update!(stamina: 2, stamina_max: 6)
    @bram.deprive!

    get character_path(@bram)

    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram, :stamina)}" do
      assert_select "button[aria-label='Increase Stamina'][disabled][title='Cannot increase Stamina while Deprived']"
      assert_select "button[aria-label='Decrease Stamina']:not([disabled])"
    end
  end

  test "stat patch blocks positive stamina delta while deprived and allows it after undepriving" do
    sign_in_as(@alice)
    @bram.update!(stamina: 2, stamina_max: 6)
    @bram.deprive!

    patch character_stat_path(@bram, :stamina), params: { delta: 1 }
    assert_response :redirect
    assert_equal 2, @bram.reload.stamina

    patch character_stat_path(@bram, :stamina), params: { delta: -1 }
    assert_response :redirect
    assert_equal 1, @bram.reload.stamina

    @bram.undeprive!

    patch character_stat_path(@bram, :stamina), params: { delta: 1 }
    assert_response :redirect
    assert_equal 2, @bram.reload.stamina
  end
end
