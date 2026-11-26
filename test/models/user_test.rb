require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal("downcased@example.com", user.email_address)
  end

  test "normalizes name and falls back to email_address for display_name" do
    user = User.new(email_address: "player@example.com", name: "  Alice  ")
    assert_equal "Alice", user.name
    assert_equal "Alice", user.display_name

    user.name = "   "
    assert_nil user.name
    assert_equal "player@example.com", user.display_name
  end

  test "validates name max length" do
    user = User.new(email_address: "long@example.com", name: "A" * 81, password: "password123", password_confirmation: "password123")
    assert_not user.valid?
    assert_includes user.errors[:name], "is too long (maximum is 80 characters)"
  end

  test "validates email_address presence, uniqueness, and format" do
    blank_user = User.new(email_address: " ", password: "password123", password_confirmation: "password123")
    assert_not blank_user.valid?
    assert_includes blank_user.errors[:email_address], "can't be blank"

    duplicate = User.new(email_address: " ALICE@EXAMPLE.COM ", password: "password123", password_confirmation: "password123")
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:email_address], "has already been taken"

    invalid_email = User.new(email_address: "not-an-email", password: "password123", password_confirmation: "password123")
    assert_not invalid_email.valid?
    assert_includes invalid_email.errors[:email_address], "is invalid"
  end

  test "validates minimum password length when password is provided" do
    short_user = User.new(email_address: "short@example.com", password: "short", password_confirmation: "short")
    assert_not short_user.valid?
    assert_includes short_user.errors[:password], "is too short (minimum is 8 characters)"
  end

  test "defaults theme to system, normalizes, validates, and maps color_scheme_meta_content" do
    user = User.new(email_address: "theme@example.com", password: "password123", password_confirmation: "password123")
    assert_equal "system", user.theme
    assert_equal "light dark", user.color_scheme_meta_content

    user.theme = "  DARK  "
    assert_equal "dark", user.theme
    assert_equal "dark", user.color_scheme_meta_content
    assert user.valid?

    user.theme = "light"
    assert_equal "light", user.color_scheme_meta_content
    assert user.valid?

    user.theme = "neon"
    assert_not user.valid?
    assert_includes user.errors[:theme], "is not included in the list"
  end
end
