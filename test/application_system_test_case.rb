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

  # Chrome --headless renders native Save Password / Password Leak bubbles over the
  # top-right viewport after sign-in, intercepting clicks without firing DOM events.
  disable_password_manager = ->(driver_options) do
    driver_options.add_preference(:credentials_enable_service, false)
    driver_options.add_preference("profile.password_manager_enabled", false)
    driver_options.add_preference("profile.password_manager_leak_detection", false)
  end

  if ENV["CAPYBARA_SERVER_PORT"]
    served_by host: "0.0.0.0", port: ENV["CAPYBARA_SERVER_PORT"]
    Capybara.app_host = "http://rails-app:#{ENV["CAPYBARA_SERVER_PORT"]}"

    driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ], options: {
      browser: :remote,
      url: "http://#{ENV["SELENIUM_HOST"]}:4444"
    }, &disable_password_manager
  else
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ], &disable_password_manager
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
