require "test_helper"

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
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]
  end

  private
    def sign_in_as(user, password: "password123")
      visit new_session_path
      fill_in "Email", with: user.email_address
      fill_in "Password", with: password
      click_button "Sign in"
      assert_button "Sign out"
    end
end
