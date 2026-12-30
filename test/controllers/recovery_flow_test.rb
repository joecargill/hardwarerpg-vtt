require "test_helper"

class RecoveryFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @gm = users(:gm)
    @bram = characters(:bram)
  end

  test "owner and GM can open recovery modal, perform quick rests, and record extended recovery" do
    sign_in_as(@alice)

    get character_path(@bram)
    assert_response :success
    assert_select "#header_actions_character_#{@bram.id} a", text: "Recovery"

    @bram.update!(body: 10)
    get new_character_recovery_path(@bram)
    assert_response :success
    assert_select "h2", "Recovery"
    assert_select "label", text: /Healing/
    assert_select "p", text: "Restores max attributes"
    assert_select "li", text: "BOD 10 → 14"

    @bram.update!(stamina: 2)
    post character_recovery_path(@bram), params: { mode: "short_rest" }
    assert_redirected_to character_path(@bram)
    assert_equal @bram.stamina_max, @bram.reload.stamina

    wound = @bram.add_condition!(:wound, value: 3, source: "gunshot")
    @bram.add_fatigue!
    @bram.update!(gold: 500)

    post character_recovery_path(@bram), params: {
      mode: "extended",
      treatment: "hospital",
      duration: 2,
      unit: "days"
    }
    assert_redirected_to character_path(@bram)
    assert_equal 0, @bram.reload.fatigue_count
    assert_equal 100, @bram.gold
    assert_equal 14, wound.reload.recovery_progress

    # Condition detail modal shows recovery progress while slot card does not
    get character_path(@bram)
    assert_response :success
    assert_select "#character_#{@bram.id} [data-item-id='#{wound.id}'] [style*='width:']", count: 0

    get character_condition_path(@bram, wound)
    assert_response :success
    assert_select "span", text: /\bpts\b/, count: 0
    assert_select "p", /1 week at home · 1 day in Hospital/
  end

  test "attribute restoration is derived server-side from 7+ day recovery duration" do
    sign_in_as(@alice)
    @bram.update!(body: 10, agility: 8)

    post character_recovery_path(@bram), params: {
      mode: "extended",
      treatment: "home",
      duration: 6,
      unit: "days",
      restore_attributes: "1"
    }
    assert_redirected_to character_path(@bram)
    assert_equal 10, @bram.reload.body
    assert_equal 8, @bram.agility

    post character_recovery_path(@bram), params: {
      mode: "extended",
      treatment: "home",
      duration: 1,
      unit: "weeks"
    }
    assert_redirected_to character_path(@bram)
    assert_equal @bram.body_max, @bram.reload.body
    assert_equal @bram.agility_max, @bram.agility
  end

  test "insufficient creds in turbo frame returns 422 with inline alert" do
    sign_in_as(@alice)
    @bram.update!(gold: 50)

    post character_recovery_path(@bram),
         params: { mode: "extended", treatment: "hospital", duration: 1, unit: "days" },
         headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", /Not enough creds/
  end

  test "other players cannot open or submit recovery for another player's character" do
    sign_in_as(@bob)

    get new_character_recovery_path(@bram)
    assert_redirected_to character_path(@bram)

    @bram.add_fatigue!
    post character_recovery_path(@bram), params: { mode: "nights_rest" }
    assert_redirected_to character_path(@bram)
    assert_equal 1, @bram.reload.fatigue_count

    sign_in_as(@gm)
    post character_recovery_path(@bram), params: { mode: "nights_rest" }
    assert_redirected_to character_path(@bram)
    assert_equal 0, @bram.reload.fatigue_count
  end

  test "character sheet pads scar numbers to three digits when character has 100 or more scars" do
    base_time = Time.current - 200.seconds
    rows = 100.times.map do |idx|
      ts = base_time + idx.seconds
      {
        character_id: @bram.id,
        condition_kind: "wound",
        condition_source: "gunshot",
        description: "Gunshot: Scar #{idx + 1}",
        created_at: ts,
        updated_at: ts
      }
    end
    CharacterScar.insert_all!(rows)

    sign_in_as(@alice)
    get character_path(@bram)
    assert_response :success

    assert_select "section#scars_character_#{@bram.id} ol[role='list'] > li > span:first-child" do |markers|
      assert_equal 100, markers.size
      assert_equal "001.", markers[0].text.strip
      assert_equal "010.", markers[9].text.strip
      assert_equal "099.", markers[98].text.strip
      assert_equal "100.", markers[99].text.strip
    end
  end
end
