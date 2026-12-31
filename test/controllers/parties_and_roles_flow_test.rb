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
    @bram.deprive!
    @bram.update!(stamina: 0)
    sign_in_as(@alice)
    get parties_path
    assert_response :success
    assert_select "section.panel-module header .panel-module-bar" do
      assert_select "h2.panel-module-title a[href='#{party_path(@iron_lanterns)}']", text: "The Iron Lanterns"
      assert_select "span", text: "Game Master"
    end
    assert_select "a", text: "The Rust Syndicate"
    assert_select "#list_row_character_#{@bram.id}" do
      assert_select "a[href='#{character_path(@bram)}']", text: "Bram"
      assert_select "span", text: "(you)", count: 0
      assert_select "[data-character-deprived]", count: 0
      assert_select "[data-character-status]", count: 0
    end
    assert_select "#list_row_character_#{@lyra.id}" do
      assert_select "a[href='#{character_path(@lyra)}']", text: "Lyra"
    end

    sign_in_as(@bob)
    get parties_path
    assert_response :success
    assert_select "a", text: "The Iron Lanterns"
    assert_select "a", text: "The Rust Syndicate", count: 0

    sign_in_as(@outsider)
    get parties_path
    assert_response :success
    assert_select "section.panel-module header .panel-module-bar h2.panel-module-title", text: "Create your first party"
  end

  test "characters index shows only current user player characters across parties" do
    sign_in_as(@alice)
    get characters_path
    assert_response :success
    assert_select "section#list_row_character_#{@bram.id}.panel-module header .panel-module-bar" do
      assert_select "h2.panel-module-title a[href='#{character_path(@bram)}']", text: "Bram"
      assert_select "[data-character-background].panel-module-meta", text: @bram.background_name
      assert_select "a[href='#{party_path(@iron_lanterns)}'].panel-module-meta", text: @iron_lanterns.name
    end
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
      post party_characters_path(@iron_lanterns), params: { character: Character.roll_profile.merge(name: "Garrick") }
    end
    garrick = @iron_lanterns.characters.find_by!(name: "Garrick")
    assert garrick.unassigned?

    sign_in_as(@bob)
    assert_difference -> { @iron_lanterns.characters.count }, 1 do
      post party_characters_path(@iron_lanterns), params: { character: Character.roll_profile.merge(name: "Mira") }
    end
    mira = @iron_lanterns.characters.find_by!(name: "Mira")
    assert_equal @bob, mira.user
  end

  test "GM assigns unassigned characters from Manage Party while players cannot self-adopt or see Unassigned" do
    sign_in_as(@bob)
    get party_path(@iron_lanterns)
    assert_response :success
    assert_select "#character_#{@pip.id} header", text: /\(Unassigned\)/, count: 0
    assert_select "#character_#{@pip.id} header button", text: /Adopt/, count: 0
    assert_select "#list_row_character_#{@pip.id}", text: /\(Unassigned\)/, count: 0

    get character_path(@pip)
    assert_response :success
    assert_select "header span", text: /Unassigned/, count: 0
    assert_select "button", text: /Adopt Character/, count: 0

    get new_character_assignment_path(@pip), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_redirected_to party_path(@iron_lanterns)

    post character_assignment_path(@pip), params: { user_id: @bob.id }
    assert_redirected_to party_path(@iron_lanterns)
    assert @pip.reload.unassigned?

    sign_in_as(@gm)
    get new_character_assignment_path(@pip), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "Assign #{@pip.name}"
      assert_select "input[type='radio'][name='user_id'][value='#{@alice.id}']"
      assert_select "input[type='radio'][name='user_id'][value='#{@bob.id}']"
      assert_select "input[type='radio'][name='user_id'][value='#{@gm.id}']", count: 0
      assert_select "footer.modal-footer > .modal-footer-row" do
        assert_select "a.w-full[href='#{party_management_path(@iron_lanterns)}']", text: "Cancel"
        assert_select "input.w-full[type='submit'][value='Assign']"
      end
    end

    post character_assignment_path(@pip), params: { user_id: "" }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "turbo-frame#item_editor_frame [role='alert']"

    post character_assignment_path(@pip), params: { user_id: @gm.id }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "turbo-frame#item_editor_frame [role='alert']"

    post character_assignment_path(@pip), params: { user_id: @bob.id }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_redirected_to party_management_path(@iron_lanterns)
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

  test "players cannot modify characters they do not own and see them read-only" do
    sign_in_as(@alice)
    lyra_sword = @lyra.pack.add_item!(name: "Lyra Blade", slot_position: 0, item_category: "weapon", die_sides: 6)
    lyra_armor = @lyra.pack.add_item!(name: "Lyra Jacket", slot_position: 1, item_category: "protection", armor_option: "1")
    lyra_medkit = @lyra.pack.add_item!(name: "Lyra Medkit", slot_position: 2, item_category: "consumable", uses_max: 3)
    lyra_petty = @lyra.pack.add_item!(name: "Lyra Coin", petty: true)
    lyra_wound = @lyra.add_condition!(:wound, value: 2, source: "gunshot")
    lyra_implant = @lyra.installed_cyberware.add_item!(name: "Lyra Optic", item_category: "cyberware")

    # Cannot adjust stats, Creds, or conditions on unowned (@lyra) or unassigned (@pip) characters
    patch character_stat_path(@lyra, :stamina), params: { delta: -1 }
    assert_redirected_to character_path(@lyra)
    assert_equal 4, @lyra.reload.stamina

    patch character_gold_path(@lyra), params: { delta: 7 }
    assert_redirected_to party_path(@iron_lanterns)
    assert_equal 10, @lyra.reload.gold

    assert_no_difference -> { @pip.pack.items.active.conditions.count } do
      post character_conditions_path(@pip), params: { kind: "wound" }
      post character_conditions_path(@pip), params: { kind: "strain" }
    end

    patch character_condition_path(@lyra, lyra_wound), params: { condition_source: "crushing", delta: 1, condition_value: 5 }
    assert_equal "gunshot", lyra_wound.reload.condition_source
    assert_equal 2, lyra_wound.condition_value
    assert_no_difference -> { @lyra.pack.items.active.conditions.count } do
      delete character_condition_path(@lyra, lyra_wound)
    end

    # Cannot add, edit, equip, use, trash, or move items inside unowned/unassigned character inventories
    assert_no_difference -> { @lyra.pack.items.active.count } do
      post container_items_path(@lyra.pack), params: { item: { name: "Injected", slot_position: 5 } }
      post container_items_path(@pip.pack), params: { item: { name: "Injected", slot_position: 0 } }
    end

    patch item_path(lyra_sword), params: { item: { name: "Stolen" } }
    assert_equal "Lyra Blade", lyra_sword.reload.name

    patch item_equipping_path(lyra_armor), params: { equipped: true }
    assert_not lyra_armor.reload.equipped?

    patch item_uses_path(lyra_medkit), params: { delta: -1 }
    assert_equal 3, lyra_medkit.reload.uses

    post item_trashing_path(lyra_sword), as: :json
    assert_response :forbidden
    assert lyra_sword.reload.active?

    patch item_move_path(lyra_sword), params: { container_id: @bram.pack.id }, as: :json
    assert_response :unprocessable_entity
    assert_equal @lyra.pack, lyra_sword.reload.container

    patch item_move_path(lyra_sword), params: { container_id: @lyra.pack.id, slot_position: 4 }, as: :json
    assert_response :unprocessable_entity
    assert_equal 0, lyra_sword.reload.slot_position

    # Read-only UI on unowned character sheet, item modal, and condition modal
    get character_path(@lyra)
    assert_response :success
    assert_select "#stats_character_#{@lyra.id} button", count: 0
    assert_select "#gold_character_#{@lyra.id} a", count: 0
    assert_select "#character_#{@lyra.id} a[href='#{new_character_condition_path(@lyra)}']", count: 0
    assert_select "#character_#{@lyra.id} a[href='#{party_trash_path(@iron_lanterns, character_id: @lyra.id)}']", count: 0
    assert_select "#character_#{@lyra.id} a[href*='#{new_container_item_path(@lyra.pack)}']", count: 0
    assert_select "#character_#{@lyra.id} .slot-empty-addable", count: 0
    assert_select "#character_#{@lyra.id} .slot-empty-plus", count: 0
    assert_select "#character_#{@lyra.id} button.item-move-handle", count: 0
    assert_select "#character_#{@lyra.id} [data-controller='swipe-delete']", count: 0
    assert_select "#installed_cyberware_character_#{@lyra.id} [data-controller='swipe-delete']", count: 0
    assert_select "#installed_cyberware_character_#{@lyra.id} a[href='#{new_character_cyberware_installation_path(@lyra)}']", count: 0
    assert_select "#card_item_#{lyra_petty.id} [data-controller='swipe-delete']", count: 0
    assert_select "#stats_character_#{@lyra.id} .min-h-10.sm\\:min-h-7", count: 4
    assert_select "#character_#{@lyra.id} header .grid", count: 0
    assert_select "#character_#{@lyra.id} header .justify-between", count: 1
    assert_select "#installed_cyberware_character_#{@lyra.id} header .min-h-10.sm\\:min-h-8", count: 1
    assert_select "#character_#{@lyra.id} [data-petty-list].min-h-12.sm\\:min-h-9", count: 1

    get character_path(@bram)
    assert_response :success
    assert_select "#character_#{@bram.id} a.slot-empty.slot-empty-addable .slot-empty-plus", text: "+"

    get item_path(lyra_medkit), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "footer", count: 0
    assert_select "form[action='#{item_uses_path(lyra_medkit)}']", count: 0

    get item_path(lyra_armor), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "form[action='#{item_equipping_path(lyra_armor)}']", count: 0
    assert_select "button[role='switch'][disabled]"

    get item_path(lyra_implant), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "footer", count: 0

    get character_condition_path(@lyra, lyra_wound), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "form", count: 0
    assert_select "footer", count: 0
  end

  test "players can move items into another character's next available slot and take trashed items from other characters" do
    sign_in_as(@alice)
    @lyra.pack.add_item!(name: "Lyra Pack Item", slot_position: 0)
    bram_rope = @bram.pack.add_item!(name: "Rope", slot_position: 0)

    # Exception (a): Alice moves Bram's item into Lyra's pack; even if slot_position 0 is passed, it goes to next available slot (1)
    patch item_move_path(bram_rope), params: { container_id: @lyra.pack.id, slot_position: 0 }, as: :json
    assert_response :ok
    assert_equal @lyra.pack, bram_rope.reload.container
    assert_equal 1, bram_rope.slot_position

    # Exception (b): Alice can take an item trashed by Lyra into Bram's pack or shared storage (but not into Lyra's pack)
    lyra_trashed = @lyra.pack.add_item!(name: "Lyra Compass", slot_position: 2)
    lyra_trashed.trash!

    delete item_trashing_path(lyra_trashed), params: { character_id: @lyra.id }
    assert_redirected_to character_path(@lyra)
    assert lyra_trashed.reload.trashed?

    delete item_trashing_path(lyra_trashed), params: { character_id: @bram.id }
    assert_redirected_to character_path(@bram)
    assert lyra_trashed.reload.active?
    assert_equal @bram.pack, lyra_trashed.container
  end

  test "game master can manage all characters in their party as if owner" do
    sign_in_as(@gm)
    lyra_sword = @lyra.pack.add_item!(name: "Lyra Blade", slot_position: 0, item_category: "weapon", die_sides: 6)

    patch character_stat_path(@lyra, :stamina), params: { delta: -1 }
    assert_equal 3, @lyra.reload.stamina

    patch character_gold_path(@lyra), params: { delta: 7 }
    assert_equal 17, @lyra.reload.gold

    assert_difference -> { @pip.pack.items.active.wounds.count }, 1 do
      post character_conditions_path(@pip), params: { kind: "wound" }
    end

    patch item_path(lyra_sword), params: { item: { name: "GM Renamed Blade" } }
    assert_equal "GM Renamed Blade", lyra_sword.reload.name

    post item_trashing_path(lyra_sword), as: :json
    assert_response :ok
    assert lyra_sword.reload.trashed?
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

  test "GM can manage party, rename party, delete characters, and remove players while players see View Party read-only" do
    sign_in_as(@bob)
    get party_path(@iron_lanterns)
    assert_response :success
    assert_select "a[href='#{party_management_path(@iron_lanterns)}'][data-turbo-frame='item_editor_frame']", text: "View Party"
    assert_select "a", text: "Manage Party", count: 0

    get party_management_path(@iron_lanterns), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "View Party"
      assert_select "h3.field-label", text: "Game Master"
      assert_select "p", text: @iron_lanterns.name
      assert_select "p", text: @bram.name
      assert_select "p", text: @bob.display_name
      assert_select "p", text: @gm.display_name
      assert_select "form", count: 0
      assert_select "button", text: /Unassign|Delete|Remove/, count: 0
    end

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
    assert_select "details[data-controller='popover'][data-action='toggle->popover#toggle'] summary", text: /Invite Players/

    get party_management_path(@iron_lanterns), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "h2", text: "Manage Party"
      assert_select "form[action='#{party_path(@iron_lanterns)}'][data-keep-dialog-open='true'] input[name='party[name]'][value='The Iron Lanterns']"
      assert_select "form[action='#{character_assignment_path(@bram)}'][data-keep-dialog-open='true'] button[aria-label='Unassign #{@bram.name}']"
      assert_select "a.btn-primary[href='#{new_character_assignment_path(@pip)}'][aria-label='Assign #{@pip.name}']", text: "Assign"
      assert_select "p", text: "Unassigned", count: 0
      assert_select "form[action='#{character_assignment_path(@pip)}']", count: 0
      assert_select "form[action='#{party_character_path(@iron_lanterns, @pip)}']" do
        assert_select "button.btn-danger-monochrome.btn-sm[aria-label='Remove #{@pip.name}'][data-turbo-confirm*='This cannot be undone.']", text: "Remove"
      end
      assert_select "form[action='#{party_membership_path(@iron_lanterns, bob_membership)}'] button.btn-danger-monochrome.btn-sm"
      assert_select "section:has(> h3.field-label:contains('Game Master'))" do
        assert_select "h3.field-label", text: "Game Master"
        assert_select "p", text: @gm.display_name
      end
    end

    delete character_assignment_path(@bram), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_redirected_to party_management_path(@iron_lanterns)
    assert @bram.reload.unassigned?

    get character_path(@lyra)
    assert_response :success
    assert_select "button", text: "Unassign", count: 0

    sign_in_as(@bob)
    get character_path(@lyra)
    assert_response :success
    assert_select "button", text: "Unassign", count: 0

    sign_in_as(@gm)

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
