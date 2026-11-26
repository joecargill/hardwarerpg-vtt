require "test_helper"

class StyleguidesControllerTest < ActionDispatch::IntegrationTest
  test "renders styleguide without authentication in test/dev" do
    get styleguide_path
    assert_response :success
    assert_select "h1", "Hardware RPG VTT Styleguide"
    assert_select "[data-controller='theme']"
  end
end
