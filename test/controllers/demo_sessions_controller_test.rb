require "test_helper"

class DemoSessionsControllerTest < ActionDispatch::IntegrationTest
  test "sign in page shows Try Live Demo button when enabled and hides it when disabled" do
    original = ENV["DEMO_MODE"]

    ENV["DEMO_MODE"] = "true"
    get new_session_path
    assert_response :success
    assert_select "form[action='#{demo_session_path}'] button", text: "Try Live Demo"

    ENV["DEMO_MODE"] = "false"
    get new_session_path
    assert_response :success
    assert_select "form[action='#{demo_session_path}']", count: 0
  ensure
    if original.nil?
      ENV.delete("DEMO_MODE")
    else
      ENV["DEMO_MODE"] = original
    end
  end

  test "POST /demo_session signs into demo player, ignores stale return_to, and shows Demo Mode banner" do
    # Trigger a stale return_to URL as a guest before clicking Try Live Demo
    get party_path(parties(:iron_lanterns))
    assert_redirected_to new_session_path

    post demo_session_path
    player = DemoSandbox.player
    party = DemoSandbox.party

    assert_redirected_to party_path(party)
    assert party.player?(player)
    assert_not party.game_master?(player)
    assert cookies[:session_id]

    follow_redirect!
    assert_response :success
    assert_select "meta[name='color-scheme'][content='light']"
    assert_select "span", text: "Demo Player"
    assert_select "div", text: /Demo Mode/
  end

  test "POST /demo_session redirects with alert when DEMO_MODE is false" do
    original = ENV["DEMO_MODE"]
    ENV["DEMO_MODE"] = "false"

    post demo_session_path
    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
  ensure
    if original.nil?
      ENV.delete("DEMO_MODE")
    else
      ENV["DEMO_MODE"] = original
    end
  end

  test "demo users cannot sign in via password form" do
    player, = DemoSandbox.reset!
    player.update!(password: "SecretPass123!", password_confirmation: "SecretPass123!")

    post session_path, params: { email_address: player.email_address, password: "SecretPass123!" }
    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
  end

  test "demo users cannot reset passwords via email or token" do
    player, = DemoSandbox.reset!

    assert_no_enqueued_emails do
      post passwords_path, params: { email_address: player.email_address }
    end
    assert_redirected_to new_session_path

    token = player.password_reset_token
    assert_no_changes -> { player.reload.password_digest } do
      put password_path(token), params: { password: "NewPassword123!", password_confirmation: "NewPassword123!" }
      assert_redirected_to new_session_path
    end
  end

  test "demo user cannot update profile settings" do
    post demo_session_path
    player = DemoSandbox.player

    get edit_profile_path
    assert_response :success
    assert_select "p", text: /Profile settings are locked/

    patch profile_path, params: { user: { name: "Hacked Name", theme: "dark" } }
    assert_redirected_to edit_profile_path
    assert_equal "Demo Player", player.reload.name
    assert_equal "light", player.theme
  end

  test "demo user cannot create parties and + New Party button is hidden" do
    post demo_session_path

    get parties_path
    assert_response :success
    assert_select "summary", text: "+ New Party", count: 0

    assert_no_difference -> { Party.count } do
      post parties_path, params: { party: { name: "Rogue Party" } }
      assert_redirected_to parties_path
    end
  end

  test "demo user cannot accept real party invites and real users cannot accept demo party invites" do
    real_party = parties(:iron_lanterns)
    real_invite = real_party.generate_invite!(created_by: users(:gm))

    post demo_session_path
    get invite_path(real_invite.token)
    assert_response :success
    assert_select "button", text: "Join Party as Player", count: 0

    assert_no_difference -> { real_party.party_memberships.count } do
      post invite_acceptance_path(real_invite.token)
      assert_redirected_to root_path
    end

    demo_gm = User.find_by!(email_address: DemoSandbox::GM_EMAIL)
    demo_party = DemoSandbox.party
    demo_invite = demo_party.generate_invite!(created_by: demo_gm)

    assert_raises(ActiveRecord::RecordInvalid) do
      demo_invite.accept!(users(:outsider))
    end
  end

  test "demo player cannot perform GM actions in the demo party" do
    post demo_session_path
    party = DemoSandbox.party
    character = party.characters.find_by!(name: "Elena Vance")

    patch party_path(party), params: { party: { name: "Renamed" } }
    assert_redirected_to party_path(party)
    assert_equal DemoSandbox::PARTY_NAME, party.reload.name

    assert_no_difference -> { party.characters.count } do
      delete party_character_path(party, character)
      assert_redirected_to party_path(party)
    end

    assert_no_difference -> { party.trashed_items.count } do
      delete party_trash_path(party)
      assert_redirected_to party_path(party)
    end

    assert_no_difference -> { party.party_invites.count } do
      post party_invite_path(party)
      assert_redirected_to party_path(party)
    end
  end
end
