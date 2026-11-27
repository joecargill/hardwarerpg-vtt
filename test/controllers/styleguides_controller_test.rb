require "test_helper"

class StyleguidesControllerTest < ActionDispatch::IntegrationTest
  EXPECTED_FONT_FILES = %w[
    barlow-400
    barlow-400-italic
    barlow-500
    barlow-600
    barlow-700
    ibm-plex-mono-400
    ibm-plex-mono-500
    ibm-plex-mono-600
    ibm-plex-mono-700
    chakra-petch-600
    chakra-petch-700
  ].freeze

  test "renders styleguide without authentication in test/dev" do
    get styleguide_path
    assert_response :success
    assert_select "h1", "Hardware RPG VTT Styleguide"
    assert_select "[data-controller='theme']"
  end

  test "tailwind stylesheet rewrites and serves all self-hosted woff2 fonts" do
    get styleguide_path
    assert_response :success

    stylesheet_href = css_select("link[rel='stylesheet'][href*='tailwind']").first&.[]("href")
    assert_not_nil stylesheet_href, "Expected a Tailwind stylesheet link in the layout"

    get stylesheet_href
    assert_response :success
    stylesheet_body = response.body

    EXPECTED_FONT_FILES.each do |font_name|
      match = stylesheet_body.match(%r{url\("(/assets/#{Regexp.escape(font_name)}-[a-f0-9]+\.woff2)"\)})
      assert_not_nil match, "Expected fingerprinted URL for #{font_name}.woff2 in #{stylesheet_href}"

      get match[1]
      assert_response :success, "Expected #{match[1]} to serve 200 OK"
      assert_equal "font/woff2", response.media_type
    end
  end
end
