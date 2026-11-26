require "test_helper"

class PartiesAndRolesFlowTest < ActionDispatch::IntegrationTest
  setup do
    @gm = users(:gm)
    @alice = users(:alice)
    @bob = users(:bob)
    @outsider = users(:outsider)
    @iron_lanterns = parties(:iron_lanterns)
    @rust_syndicate = parties(:rust_syndicate)
    @bram = characters(:bram)
    @lyra = characters(:lyra)
    @pip = characters(:pip)
    @vex = characters(:vex)
  end

  test "unauthenticated users are redirected to sign in" do
    [
      root_path,
      parties_path,
      characters_path,
      party_path(@iron_lanterns),
      character_path(@bram)
    ].each do |path|
      get path
      assert_redirected_to new_session_path
    end
  end

  test "parties index shows all joined parties with roles and excludes other parties" do
    sign_in_as(@alice)
    get parties_path
    assert_response :success
    assert_select "a", text: "The Iron Lanterns"
    assert_select "a", text: "The Rust Syndicate"

    sign_in_as(@bob)
    get parties_path
    assert_response :success
    assert_select "a", text: "The Iron Lanterns"
    assert_select "a", text: "The Rust Syndicate", count: 0

    sign_in_as(@outsider)
    get parties_path
    assert_response :success
    assert_select "h2", text: "Create your first party"
  end

  test "characters index shows only current user player characters across parties" do
    sign_in_as(@alice)
    get characters_path
    assert_response :success
    assert_select "h2 a", text: "Bram"
    assert_select "h2 a", text: "Lyra", count: 0
    assert_select "h2 a", text: "Pip", count: 0
    assert_select "h2 a", text: "Vex", count: 0

    sign_in_as(@gm)
    get characters_path
    assert_response :success
    assert_select "h2 a", text: "Vex"
    assert_select "h2 a", text: "Bram", count: 0
  end

  test "creating a party makes current user the game master" do
    sign_in_as(@outsider)

    assert_difference -> { Party.count }, 1 do
      post parties_path, params: { party: { name: "Silver Torch" } }
    end

    created = Party.order(:id).last
    assert_redirected_to party_path(created)
    assert created.game_master?(@outsider)
  end

  test "GM creates unassigned characters and Player creates self-assigned characters" do
    sign_in_as(@gm)
    assert_difference -> { @iron_lanterns.characters.count }, 1 do
      post party_characters_path(@iron_lanterns), params: { character: { name: "Garrick" } }
    end
    garrick = @iron_lanterns.characters.find_by!(name: "Garrick")
    assert garrick.unassigned?

    sign_in_as(@bob)
    assert_difference -> { @iron_lanterns.characters.count }, 1 do
      post party_characters_path(@iron_lanterns), params: { character: { name: "Mira" } }
    end
    mira = @iron_lanterns.characters.find_by!(name: "Mira")
    assert_equal @bob, mira.user
  end

  test "player can adopt unassigned character and unassign own character; GM cannot adopt" do
    sign_in_as(@gm)
    post character_assignment_path(@pip)
    assert_redirected_to party_path(@iron_lanterns)
    assert @pip.reload.unassigned?

    sign_in_as(@bob)
    post character_assignment_path(@pip)
    assert_redirected_to party_path(@iron_lanterns)
    assert_equal @bob, @pip.reload.user

    # Another player cannot unassign bob's character
    sign_in_as(@alice)
    delete character_assignment_path(@pip)
    assert_redirected_to party_path(@iron_lanterns)
    assert_equal @bob, @pip.reload.user

    # Bob can unassign his own character
    sign_in_as(@bob)
    delete character_assignment_path(@pip)
    assert_redirected_to party_path(@iron_lanterns)
    assert @pip.reload.unassigned?

    # GM can unassign a player's character
    sign_in_as(@gm)
    delete character_assignment_path(@bram)
    assert_redirected_to party_path(@iron_lanterns)
    assert @bram.reload.unassigned?
  end

  test "players have no restrictions interacting with other players or unassigned characters in same party" do
    sign_in_as(@alice)

    # Alice manipulates Bob's character (Lyra) and unassigned character (Pip)
    patch character_gold_path(@lyra), params: { delta: 7 }
    assert_equal 17, @lyra.reload.gold

    patch character_stat_path(@lyra, :stamina), params: { delta: -1 }
    assert_equal 3, @lyra.reload.stamina

    assert_difference -> { @pip.pack.items.active.wounds.count }, 1 do
      post character_conditions_path(@pip), params: { kind: "wound" }
    end

    assert_difference -> { @pip.pack.items.active.strains.count }, 1 do
      post character_conditions_path(@pip), params: { kind: "strain" }
    end

    post container_items_path(@lyra.pack), params: { item: { name: "Rope", slot_position: 0 } }
    rope = @lyra.pack.item_at(0)
    assert_equal "Rope", rope.name

    patch item_move_path(rope), params: { container_id: @pip.pack.id, slot_position: 2 }, as: :json
    assert_response :ok
    assert_equal @pip.pack, rope.reload.container
  end

  test "non-members cannot access another party, its characters, containers, or items" do
    item = @bram.pack.add_item!(name: "Lantern", slot_position: 0)
    sign_in_as(@bob) # Bob is in iron_lanterns, NOT rust_syndicate

    get party_path(@rust_syndicate)
    assert_response :not_found

    get character_path(@vex)
    assert_response :not_found

    sign_in_as(@outsider) # Outsider is in neither party
    get party_path(@iron_lanterns)
    assert_response :not_found

    get character_path(@bram)
    assert_response :not_found

    post container_items_path(@bram.pack), params: { item: { name: "Hack", slot_position: 1 } }
    assert_response :not_found

    patch item_move_path(item), params: { container_id: containers(:car).id, slot_position: 0 }, as: :json
    assert_response :not_found
  end

  test "GM can manage party, rename party, delete characters, and remove players while players cannot" do
    sign_in_as(@bob)
    get party_management_path(@iron_lanterns)
    assert_redirected_to party_path(@iron_lanterns)

    patch party_path(@iron_lanterns), params: { party: { name: "Hacked Name" } }
    assert_redirected_to party_path(@iron_lanterns)
    assert_equal "The Iron Lanterns", @iron_lanterns.reload.name

    delete party_character_path(@iron_lanterns, @bram)
    assert_redirected_to party_path(@iron_lanterns)
    assert Character.exists?(@bram.id)

    bob_membership = @iron_lanterns.membership_for(@bob)
    delete party_membership_path(@iron_lanterns, bob_membership)
    assert_redirected_to party_path(@iron_lanterns)
    assert @iron_lanterns.player?(@bob)

    sign_in_as(@gm)
    get party_path(@iron_lanterns)
    assert_response :success
    assert_select "a[href='#{party_management_path(@iron_lanterns)}'][data-turbo-frame='item_editor_frame']", text: "Manage Party"

    get party_management_path(@iron_lanterns), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "Manage Party"
      assert_select "form[action='#{party_path(@iron_lanterns)}'][data-keep-dialog-open='true'] input[name='party[name]'][value='The Iron Lanterns']"
      assert_select "form[action='#{party_character_path(@iron_lanterns, @pip)}']"
      assert_select "form[action='#{party_membership_path(@iron_lanterns, bob_membership)}']"
    end

    patch party_path(@iron_lanterns),
          params: { party: { name: "The Neon Jackals" } },
          headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_redirected_to party_management_path(@iron_lanterns)
    assert_equal "The Neon Jackals", @iron_lanterns.reload.name

    patch party_path(@iron_lanterns),
          params: { party: { name: "" } },
          headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "turbo-frame#item_editor_frame [role='alert']"

    assert_difference -> { @iron_lanterns.characters.count }, -1 do
      delete party_character_path(@iron_lanterns, @pip), headers: { "Turbo-Frame" => "item_editor_frame" }
    end
    assert_redirected_to party_management_path(@iron_lanterns)

    assert_difference -> { @iron_lanterns.party_memberships.count }, -1 do
      delete party_membership_path(@iron_lanterns, bob_membership), headers: { "Turbo-Frame" => "item_editor_frame" }
    end
    assert_redirected_to party_management_path(@iron_lanterns)
    assert_not @iron_lanterns.member?(@bob)
    assert @lyra.reload.unassigned?
  end

  test "GM generates, regenerates, and revokes invite links while Players cannot" do
    sign_in_as(@bob)
    post party_invite_path(@iron_lanterns)
    assert_redirected_to party_path(@iron_lanterns)
    assert_equal "active-iron-lanterns-token", @iron_lanterns.active_invite.token

    delete party_invite_path(@iron_lanterns)
    assert_redirected_to party_path(@iron_lanterns)
    assert_not_nil @iron_lanterns.active_invite

    sign_in_as(@gm)
    post party_invite_path(@iron_lanterns)
    assert_redirected_to party_path(@iron_lanterns)
    new_token = @iron_lanterns.active_invite.token
    assert_not_equal "active-iron-lanterns-token", new_token

    delete party_invite_path(@iron_lanterns)
    assert_redirected_to party_path(@iron_lanterns)
    assert_nil @iron_lanterns.active_invite
  end

  test "full invite URL flow lets unauthenticated visitor sign in and join party as player" do
    invite = party_invites(:iron_lanterns_active)

    get invite_path(invite.token)
    assert_response :success
    assert_select "h1", /Join The Iron Lanterns/

    post session_path, params: { email_address: @outsider.email_address, password: "password123" }
    assert_redirected_to invite_path(invite.token)

    follow_redirect!
    assert_response :success
    assert_select "button", "Join Party as Player"

    assert_difference -> { @iron_lanterns.party_memberships.count }, 1 do
      post invite_acceptance_path(invite.token)
    end

    assert_redirected_to party_path(@iron_lanterns)
    assert @iron_lanterns.player?(@outsider)
  end

  test "revoked or unknown invite links render invalid state and reject acceptance" do
    revoked = party_invites(:iron_lanterns_revoked)

    get invite_path(revoked.token)
    assert_response :success
    assert_select "h1", /invalid or revoked/i

    sign_in_as(@outsider)
    post invite_acceptance_path(revoked.token)
    assert_redirected_to root_path
    assert_not @iron_lanterns.member?(@outsider)
  end
end
