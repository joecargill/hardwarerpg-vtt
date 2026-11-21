require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  test "new renders signup page for guests and redirects signed-in users" do
    get new_registration_path
    assert_response :success

    sign_in_as(users(:alice))
    get new_registration_path
    assert_redirected_to root_path
  end

  test "create registers user with optional name, starts session, and redirects to root" do
    assert_difference -> { User.count }, 1 do
      post registration_path, params: {
        user: {
          name: "  Kira  ",
          email_address: "  NewPlayer@Example.com ",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end

    assert_redirected_to root_url
    assert cookies[:session_id]
    created = User.order(:id).last
    assert_equal "newplayer@example.com", created.email_address
    assert_equal "Kira", created.name
    assert_equal "Kira", created.display_name
  end

  test "create redirects back to invite after signup when invite was visited first" do
    invite = party_invites(:iron_lanterns_active)

    get invite_path(invite.token)
    assert_response :success

    post registration_path, params: {
      user: {
        email_address: "invited@example.com",
        password: "password123",
        password_confirmation: "password123"
      }
    }

    assert_redirected_to invite_path(invite.token)
  end

  test "create rejects invalid registrations" do
    assert_no_difference -> { User.count } do
      post registration_path, params: {
        user: {
          email_address: users(:alice).email_address,
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end
    assert_response :unprocessable_entity

    assert_no_difference -> { User.count } do
      post registration_path, params: {
        user: {
          email_address: "fresh@example.com",
          password: "short",
          password_confirmation: "short"
        }
      }
    end
    assert_response :unprocessable_entity

    assert_no_difference -> { User.count } do
      post registration_path, params: {
        user: {
          email_address: "fresh2@example.com",
          password: "password123",
          password_confirmation: "mismatch123"
        }
      }
    end
    assert_response :unprocessable_entity
  end
end
