require "test_helper"
require "capybara/selenium/driver_specializations/chrome_driver"

# Capybara 3.40.0 passes origin: "*" to CDP Storage.clearDataForOrigin during
# ChromeDriver#reset!, which Chrome 159+ rejects as an invalid URL.
module CapybaraChromeResetPatch
  def reset!
    origin = current_url_origin if @browser
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError => e
    raise unless e.message.include?("* is not a valid URL")

    execute_cdp("Network.clearBrowserCookies")
    if origin && clear_all_storage?
      execute_cdp("Storage.clearDataForOrigin", origin: origin, storageTypes: "local_storage")
    end
  end

  private
    def current_url_origin
      uri = URI.parse(current_url.to_s)
      return nil unless %w[ http https ].include?(uri.scheme) && uri.host.present?

      port = uri.port && ![ 80, 443 ].include?(uri.port) ? ":#{uri.port}" : ""
      "#{uri.scheme}://#{uri.host}#{port}"
    rescue URI::InvalidURIError, Selenium::WebDriver::Error::WebDriverError
      nil
    end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(CapybaraChromeResetPatch)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  parallelize(workers: 1)

  if ENV["CAPYBARA_SERVER_PORT"]
    served_by host: "0.0.0.0", port: ENV["CAPYBARA_SERVER_PORT"]
    Capybara.app_host = "http://rails-app:#{ENV["CAPYBARA_SERVER_PORT"]}"

    driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ], options: {
      browser: :remote,
      url: "http://#{ENV["SELENIUM_HOST"]}:4444"
    }
  else
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ] do |driver_options|
      # Chromium headless defaults its virtual display to 800x600; match screen_size so
      # WebDriver pointer clicks at x > 800 are not dropped on Linux CI runners without Xvfb.
      driver_options.add_argument("--window-size=1400,1400")
      driver_options.add_argument("--screen-info={0,0 1400x1400}")
    end
  end

  private
    def sign_in_as(user, password: "password123")
      visit new_session_path
      assert_selector "form[action='#{session_path}']"
      fill_in "Email", with: user.email_address
      fill_in "Password", with: password
      click_button "Sign in"
      assert_button "Sign out", wait: 5
    end
end
