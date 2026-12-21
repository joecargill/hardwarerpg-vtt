module ThemePreference
  extend ActiveSupport::Concern

  included do
    after_action :sync_theme_cookie
    helper_method :color_scheme_meta_content
  end

  private
    def color_scheme_meta_content
      return Current.user.color_scheme_meta_content if Current.user

      explicit_theme(cookies[:theme]) || "light dark"
    end

    def sync_theme_cookie
      user = Current.user
      return if user.nil? || user.demo?

      # Read persisted DB value so failed profile validations do not mutate the cookie
      desired = explicit_theme(user.theme_in_database)
      return if cookies[:theme].presence == desired

      if desired
        cookies.permanent[:theme] = { value: desired, httponly: true, same_site: :lax }
      else
        cookies.delete(:theme)
      end
    end

    def explicit_theme(value)
      value if User::EXPLICIT_THEMES.include?(value)
    end
end
