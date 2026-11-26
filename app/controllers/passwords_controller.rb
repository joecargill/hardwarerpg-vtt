class PasswordsController < ApplicationController
  allow_unauthenticated_access
  before_action :set_user_by_token, only: %i[ edit update ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_password_path, alert: "Try again later." }

  def new
  end

  def create
    if (user = User.find_by(email_address: params[:email_address])) && !user.demo?
      PasswordsMailer.reset(user).deliver_later
    end

    redirect_to new_session_path, notice: "Password reset instructions sent (if user with that email address exists)."
  end

  def edit
  end

  def update
    if @user.demo?
      return redirect_to(new_session_path, alert: "Password reset is not available for demo accounts.")
    end

    permitted = params.permit(:password, :password_confirmation)
    if permitted[:password].present? && @user.update(permitted)
      @user.sessions.destroy_all
      redirect_to new_session_path, notice: "Password has been reset."
    else
      alert_message = permitted[:password].blank? ? "Password can't be blank." : @user.errors.full_messages.to_sentence
      redirect_to edit_password_path(params[:token]), alert: alert_message
    end
  end

  private
    def set_user_by_token
      @user = User.find_by_password_reset_token!(params[:token])
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      redirect_to new_password_path, alert: "Password reset link is invalid or has expired."
    end
end
