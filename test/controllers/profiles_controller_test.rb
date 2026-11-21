require "test_helper"

class ProfilesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @party = parties(:iron_lanterns)
  end

  test "unauthenticated users are redirected to sign in" do
    get edit_profile_path
    assert_redirected_to new_session_path

    patch profile_path, params: { user: { name: "Hacker" } }
    assert_redirected_to new_session_path
  end

  test "edit shows user email and display name form" do
    sign_in_as(@alice)

    get edit_profile_path
    assert_response :success
    assert_select "p", @alice.email_address
    assert_select "input[name='user[name]'][value='Alice']"
  end

  test "update sets display name, touches parties, and allows clearing back to email fallback" do
    sign_in_as(@alice)
    original_updated_at = @party.updated_at

    travel 5.seconds do
      patch profile_path, params: { user: { name: "  Lady Alice  " } }
    end

    assert_redirected_to edit_profile_path
    assert_equal "Lady Alice", @alice.reload.name
    assert_equal "Lady Alice", @alice.display_name
    assert_operator @party.reload.updated_at, :>, original_updated_at

    patch profile_path, params: { user: { name: "   " } }
    assert_redirected_to edit_profile_path
    assert_nil @alice.reload.name
    assert_equal @alice.email_address, @alice.display_name
  end

  test "update rejects name longer than 80 characters" do
    sign_in_as(@alice)

    patch profile_path, params: { user: { name: "A" * 81 } }
    assert_response :unprocessable_entity
    assert_equal "Alice", @alice.reload.name
  end

  test "party and character views show display_name with email fallback while navbar keeps email beside sign out" do
    sign_in_as(@alice)

    get party_path(@party)
    assert_response :success
    # Navbar link beside Sign out shows Current.user.email_address
    assert_select "header a[href=?]", edit_profile_path, text: /#{Regexp.escape(@alice.email_address)}/
    # Lyra is assigned to bob (no name set -> falls back to bob@example.com)
    assert_select "#character_#{characters(:lyra).id} span", text: @bob.email_address

    # Give Bob a display name and confirm party + character views show it
    @bob.update!(name: "Bob the Bold")
    get party_path(@party)
    assert_response :success
    assert_select "#character_#{characters(:lyra).id} span", text: "Bob the Bold"

    get character_path(characters(:lyra))
    assert_response :success
    assert_select "span", text: /Played by Bob the Bold/
  end
end
