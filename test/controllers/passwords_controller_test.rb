require "test_helper"

class PasswordsControllerTest < ActionDispatch::IntegrationTest
  setup { @user = users(:alice) }

  test "new" do
    get new_password_path
    assert_response :success
  end

  test "create delivers reset email with reset link" do
    perform_enqueued_jobs do
      post passwords_path, params: { email_address: @user.email_address }
    end

    assert_redirected_to new_session_path
    assert_equal 1, ActionMailer::Base.deliveries.size
    mail = ActionMailer::Base.deliveries.last
    assert_equal [ @user.email_address ], mail.to
    assert_equal "Reset your Hardware RPG VTT password", mail.subject
    assert_match %r{/passwords/.+/edit}, mail.text_part.body.decoded

    follow_redirect!
    assert_notice "reset instructions sent"
  end

  test "create for an unknown user redirects but sends no mail" do
    post passwords_path, params: { email_address: "missing-user@example.com" }
    assert_enqueued_emails 0
    assert_redirected_to new_session_path

    follow_redirect!
    assert_notice "reset instructions sent"
  end

  test "edit" do
    get edit_password_path(@user.password_reset_token)
    assert_response :success
  end

  test "edit with invalid password reset token" do
    get edit_password_path("invalid token")
    assert_redirected_to new_password_path

    follow_redirect!
    assert_notice "reset link is invalid"
  end

  test "update resets password and allows signing in with new password" do
    assert_changes -> { @user.reload.password_digest } do
      put password_path(@user.password_reset_token),
          params: { password: "newpassword123", password_confirmation: "newpassword123" }
      assert_redirected_to new_session_path
    end

    follow_redirect!
    assert_notice "Password has been reset"

    post session_path, params: { email_address: @user.email_address, password: "newpassword123" }
    assert_redirected_to root_path
  end

  test "update rejects non-matching, short, or blank passwords" do
    token = @user.password_reset_token

    assert_no_changes -> { @user.reload.password_digest } do
      put password_path(token), params: { password: "newpassword123", password_confirmation: "different123" }
      assert_redirected_to edit_password_path(token)
    end
    follow_redirect!
    assert_notice "Password confirmation doesn't match"

    assert_no_changes -> { @user.reload.password_digest } do
      put password_path(token), params: { password: "short", password_confirmation: "short" }
      assert_redirected_to edit_password_path(token)
    end
    follow_redirect!
    assert_notice "Password is too short"

    assert_no_changes -> { @user.reload.password_digest } do
      put password_path(token), params: { password: "", password_confirmation: "" }
      assert_redirected_to edit_password_path(token)
    end
    follow_redirect!
    assert_notice "Password can't be blank"
  end

  private
    def assert_notice(text)
      assert_select "div", /#{Regexp.escape(text)}/
    end
end
