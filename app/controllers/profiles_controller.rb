class ProfilesController < ApplicationController
  def edit
    @user = Current.user
    return_path = safe_return_path(request.referer)
    session[:profile_return_to] = return_path if return_path.present?
  end

  def update
    @user = Current.user
    if @user.demo?
      return redirect_to(edit_profile_path, alert: "Profile settings cannot be changed on the demo account.", status: :see_other)
    end

    if @user.update(profile_params)
      destination = safe_return_path(session.delete(:profile_return_to)) || root_path
      redirect_to destination, notice: "Settings saved."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def profile_params
      params.require(:user).permit(:name, :theme)
    end

    def safe_return_path(raw_url)
      return nil if raw_url.blank?

      uri = URI.parse(raw_url.to_s)
      return nil if (uri.scheme.present? || uri.host.present?) && uri.host != request.host

      path = uri.path.to_s
      return nil unless path.start_with?("/") && !path.start_with?("//")
      return nil if path == edit_profile_path || path == profile_path

      uri.query.present? ? "#{path}?#{uri.query}" : path
    rescue URI::InvalidURIError
      nil
    end
end
