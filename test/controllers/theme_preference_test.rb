require "test_helper"

class ThemePreferenceTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
  end

  test "guest with no theme cookie defaults to light dark" do
    get new_session_path
    assert_response :success
    assert_select "meta[name='color-scheme'][content='light dark']"
  end

  test "signing in with dark theme sets httponly cookie and persists across unauthenticated pages after sign out" do
    @alice.update!(theme: "dark")

    post session_path, params: { email_address: @alice.email_address, password: "password123" }
    assert_redirected_to root_path
    assert_equal "dark", cookies[:theme]
    assert_match(/theme=dark;.*httponly/i, response.headers["Set-Cookie"].to_s)

    delete session_path
    assert_redirected_to new_session_path
    assert_equal "dark", cookies[:theme]

    [ new_session_path, new_registration_path, new_password_path ].each do |path|
      get path
      assert_response :success
      assert_select "meta[name='color-scheme'][content='dark']"
    end
  end

  test "updating profile theme updates or clears cookie and persists after sign out" do
    sign_in_as(@alice)

    patch profile_path, params: { user: { theme: "light" } }
    assert_redirected_to root_path
    assert_equal "light", cookies[:theme]

    delete session_path
    get new_session_path
    assert_response :success
    assert_select "meta[name='color-scheme'][content='light']"

    sign_in_as(@alice)
    patch profile_path, params: { user: { theme: "system" } }
    assert_redirected_to root_path
    assert_empty cookies[:theme]

    delete session_path
    get new_session_path
    assert_response :success
    assert_select "meta[name='color-scheme'][content='light dark']"
  end

  test "cross-device theme change in database syncs cookie on next request or sign out" do
    @alice.update!(theme: "light")
    post session_path, params: { email_address: @alice.email_address, password: "password123" }
    assert_equal "light", cookies[:theme]

    @alice.update!(theme: "dark")
    delete session_path
    assert_equal "dark", cookies[:theme]

    get new_session_path
    assert_response :success
    assert_select "meta[name='color-scheme'][content='dark']"
  end

  test "failed profile update does not overwrite or clear existing theme cookie" do
    @alice.update!(theme: "dark")
    post session_path, params: { email_address: @alice.email_address, password: "password123" }
    assert_equal "dark", cookies[:theme]

    patch profile_path, params: { user: { theme: "sepia" } }
    assert_response :unprocessable_entity
    assert_equal "dark", cookies[:theme]

    patch profile_path, params: { user: { name: "A" * 81, theme: "system" } }
    assert_response :unprocessable_entity
    assert_equal "dark", cookies[:theme]
  end

  test "invalid theme cookie value falls back to light dark for guests" do
    cookies[:theme] = "sepia"

    get new_session_path
    assert_response :success
    assert_select "meta[name='color-scheme'][content='light dark']"
  end

  test "demo session does not overwrite real user theme cookie" do
    @alice.update!(theme: "dark")
    post session_path, params: { email_address: @alice.email_address, password: "password123" }
    delete session_path
    assert_equal "dark", cookies[:theme]

    post demo_session_path
    assert_redirected_to party_path(DemoSandbox.party)
    assert_equal "dark", cookies[:theme]

    delete session_path
    assert_equal "dark", cookies[:theme]

    get new_session_path
    assert_response :success
    assert_select "meta[name='color-scheme'][content='dark']"
  end

  test "already synced cookie does not emit redundant Set-Cookie headers" do
    @alice.update!(theme: "dark")
    post session_path, params: { email_address: @alice.email_address, password: "password123" }
    assert_equal "dark", cookies[:theme]

    get parties_path
    assert_response :success
    assert_no_match(/\btheme=/, response.headers["Set-Cookie"].to_s)
  end
end
