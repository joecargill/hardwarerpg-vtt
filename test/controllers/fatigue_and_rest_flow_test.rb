require "test_helper"

class FatigueAndRestFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @gm = users(:gm)
    @party = parties(:iron_lanterns)
    @bram = characters(:bram)
    @lyra = characters(:lyra)
  end

  test "owner can add, inspect, delete fatigue, and rest to clear all fatigue" do
    sign_in_as(@alice)

    assert_difference -> { @bram.pack.items.active.fatigues.count }, 1 do
      post character_fatigues_path(@bram)
    end
    assert_redirected_to character_path(@bram)

    fatigue = @bram.pack.items.active.fatigues.last
    get character_fatigue_path(@bram, fatigue)
    assert_response :success
    assert_select "h2", "Fatigue"
    assert_select "footer form[action='#{character_fatigue_path(@bram, fatigue)}'] button[aria-label='Remove Fatigue']", text: /Remove/

    assert_difference -> { @bram.pack.items.active.fatigues.count }, -1 do
      delete character_fatigue_path(@bram, fatigue)
    end
    assert_redirected_to character_path(@bram)

    2.times { @bram.add_fatigue! }
    wound = @bram.add_condition!(:wound, value: 2, source: "cutting")

    post character_recovery_path(@bram), params: { mode: "nights_rest" }
    assert_redirected_to character_path(@bram)
    assert_equal 0, @bram.reload.fatigue_count
    assert Item.exists?(wound.id)
  end

  test "adding and deleting fatigue redirects back to the referring party or character view" do
    sign_in_as(@alice)

    post character_fatigues_path(@bram),
         headers: { "HTTP_REFERER" => party_path(@party) }
    assert_redirected_to party_path(@party)
    follow_redirect!
    assert_response :success
    assert_select "#character_#{@bram.id}", text: /Fatigue/

    fatigue = @bram.pack.items.active.fatigues.last
    delete character_fatigue_path(@bram, fatigue),
           headers: { "HTTP_REFERER" => party_path(@party) }
    assert_redirected_to party_path(@party)
    assert_response :see_other
    assert_equal 0, @bram.reload.fatigue_count
  end

  test "other players cannot add, delete, or rest another player's character" do
    sign_in_as(@bob)

    assert_no_difference -> { @bram.pack.items.active.fatigues.count } do
      post character_fatigues_path(@bram)
    end
    assert_redirected_to character_path(@bram)

    fatigue = @bram.add_fatigue!
    assert_no_difference -> { @bram.pack.items.active.fatigues.count } do
      delete character_fatigue_path(@bram, fatigue)
    end

    post character_recovery_path(@bram), params: { mode: "nights_rest" }
    assert_redirected_to character_path(@bram)
    assert_equal 1, @bram.reload.fatigue_count
  end

  test "gm can manage fatigue and rest for party characters" do
    sign_in_as(@gm)

    post character_fatigues_path(@bram)
    assert_equal 1, @bram.reload.fatigue_count

    post character_recovery_path(@bram), params: { mode: "nights_rest" }
    assert_equal 0, @bram.reload.fatigue_count
  end

  test "adding fatigue when pack is full fails cleanly and items controller guards fatigue" do
    sign_in_as(@alice)
    10.times { @bram.add_fatigue! }

    assert_no_difference -> { @bram.pack.items.active.fatigues.count } do
      post character_fatigues_path(@bram)
    end
    assert_redirected_to character_path(@bram)

    fatigue = @bram.pack.items.active.fatigues.first
    get item_path(fatigue)
    assert_redirected_to party_path(@party)

    get edit_item_move_path(fatigue)
    assert_redirected_to party_path(@party)
  end

  test "fatigue cards are unmovable in the UI and move endpoint rejects fatigue and condition moves" do
    sign_in_as(@alice)

    fatigue = @bram.add_fatigue!
    wound = @bram.add_condition!(:wound, value: 2, source: "cutting")
    gear = @bram.pack.add_item!(name: "Crowbar", slot_position: 5, item_category: "gear")

    get character_path(@bram)
    assert_response :success
    assert_select "[data-drop-kind='slot'][data-container-id='#{@bram.pack.id}'][data-slot-position='#{fatigue.slot_position}'][data-immovable-slot='true']" do
      assert_select "#card_item_#{fatigue.id}" do
        assert_select "button.item-move-handle", count: 0
      end
    end

    patch item_move_path(fatigue),
          params: { container_id: @bram.pack.id, slot_position: 3 },
          as: :json
    assert_response :unprocessable_entity
    assert_equal 0, fatigue.reload.slot_position

    patch item_move_path(gear),
          params: { container_id: @bram.pack.id, slot_position: fatigue.slot_position },
          as: :json
    assert_response :unprocessable_entity
    assert_equal 5, gear.reload.slot_position
    assert_equal 0, fatigue.reload.slot_position

    patch item_move_path(wound),
          params: { container_id: @bram.pack.id, slot_position: 3 },
          as: :json
    assert_response :unprocessable_entity
    assert_equal 1, wound.reload.slot_position
  end
end
