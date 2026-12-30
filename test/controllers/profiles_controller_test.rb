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

  test "edit shows user email, display name, appearance radios, Cancel link, and Save button" do
    sign_in_as(@alice)

    get edit_profile_path
    assert_response :success
    assert_select "p", @alice.email_address
    assert_select "input[name='user[name]'][value='Alice']"
    assert_select "input[type='radio'][name='user[theme]'][value='system'][checked]"
    assert_select "input[type='radio'][name='user[theme]'][value='light']"
    assert_select "input[type='radio'][name='user[theme]'][value='dark']"
    assert_select "a[href='#{root_path}']", text: "Cancel"
    assert_select "input[type='submit'][value='Save']", count: 1
  end

  test "update via JSON persists quick theme toggle" do
    sign_in_as(@alice)

    patch profile_path, params: { user: { theme: "dark" } }, as: :json
    assert_response :ok
    assert_equal "dark", @alice.reload.theme

    patch profile_path, params: { user: { theme: "light" } }, as: :json
    assert_response :ok
    assert_equal "light", @alice.reload.theme
  end

  test "update persists theme preference and reflects it in meta color-scheme" do
    sign_in_as(@alice)

    patch profile_path, params: { user: { name: "Alice Prime", theme: "dark" } }
    assert_redirected_to root_path
    assert_equal "Alice Prime", @alice.reload.name
    assert_equal "dark", @alice.theme

    get parties_path
    assert_response :success
    assert_select "meta[name='color-scheme'][content='dark']"

    patch profile_path, params: { user: { theme: "light" } }
    assert_redirected_to root_path
    assert_equal "light", @alice.reload.theme

    get edit_profile_path
    assert_response :success
    assert_select "meta[name='color-scheme'][content='light']"

    patch profile_path, params: { user: { theme: "system" } }
    assert_redirected_to root_path
    assert_equal "system", @alice.reload.theme

    get edit_profile_path
    assert_response :success
    assert_select "meta[name='color-scheme'][content='light dark']"
  end

  test "update rejects invalid theme" do
    sign_in_as(@alice)

    patch profile_path, params: { user: { theme: "sepia" } }
    assert_response :unprocessable_entity
    assert_equal "system", @alice.reload.theme
  end

  test "update sets display name, touches parties, and allows clearing back to email fallback" do
    sign_in_as(@alice)
    original_updated_at = @party.updated_at

    travel 5.seconds do
      patch profile_path, params: { user: { name: "  Lady Alice  " } }
    end

    assert_redirected_to root_path
    assert_equal "Lady Alice", @alice.reload.name
    assert_equal "Lady Alice", @alice.display_name
    assert_operator @party.reload.updated_at, :>, original_updated_at

    patch profile_path, params: { user: { name: "   " } }
    assert_redirected_to root_path
    assert_nil @alice.reload.name
    assert_equal @alice.email_address, @alice.display_name
  end

  test "update rejects name longer than 80 characters" do
    sign_in_as(@alice)

    patch profile_path, params: { user: { name: "A" * 81 } }
    assert_response :unprocessable_entity
    assert_equal "Alice", @alice.reload.name
  end

  test "party management modal shows display_name with email fallback while character cards omit player name and navbar keeps email" do
    sign_in_as(@alice)

    get party_path(@party)
    assert_response :success
    # Navbar link beside Sign out shows Current.user.email_address
    assert_select "header a[href=?][title='Account settings']", edit_profile_path, text: /#{Regexp.escape(@alice.email_address)}/
    # Character cards on party view do not display player name
    assert_select "#character_#{characters(:lyra).id} header", text: /#{Regexp.escape(@bob.email_address)}/, count: 0

    # Party management modal (for GM) shows email fallback when Bob has no display name
    sign_in_as(users(:gm))
    get party_management_path(@party), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "p", text: "Played by #{@bob.email_address}"

    # Give Bob a display name and confirm party management modal shows it while character views omit it
    @bob.update!(name: "Bob the Bold")
    sign_in_as(@alice)
    get party_path(@party)
    assert_response :success
    assert_select "#character_#{characters(:lyra).id} header", text: /Bob the Bold/, count: 0

    get character_path(characters(:lyra))
    assert_response :success
    assert_select "span", text: /Played by Bob the Bold/, count: 0

    sign_in_as(users(:gm))
    get party_management_path(@party), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "p", text: "Played by Bob the Bold"
  end

  test "update navigates back to the previous screen visited before opening settings" do
    sign_in_as(@alice)
    bram = characters(:bram)

    get edit_profile_path, headers: { "HTTP_REFERER" => character_url(bram) }
    assert_response :success

    patch profile_path, params: { user: { name: "Alice Updated" } }
    assert_redirected_to character_path(bram)
  end

  test "update preserves previous screen across validation failures and ignores external referers" do
    sign_in_as(@alice)

    get edit_profile_path, headers: { "HTTP_REFERER" => party_url(@party) }
    assert_response :success

    patch profile_path, params: { user: { theme: "invalid" } }
    assert_response :unprocessable_entity

    patch profile_path, params: { user: { name: "Alice Again", theme: "dark" } }
    assert_redirected_to party_path(@party)

    get edit_profile_path, headers: { "HTTP_REFERER" => "https://evil.example/phish" }
    assert_response :success

    patch profile_path, params: { user: { name: "Alice Safe" } }
    assert_redirected_to root_path
  end
end
