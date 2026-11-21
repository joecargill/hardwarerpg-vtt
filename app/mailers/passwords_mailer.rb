class PasswordsMailer < ApplicationMailer
  def reset(user)
    @user = user
    mail subject: "Reset your Hardware RPG VTT password", to: user.email_address
  end
end
