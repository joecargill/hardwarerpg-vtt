module PartyAuthorization
  extend ActiveSupport::Concern

  private
    def set_party
      @party = Current.user.parties.find(params[:party_id])
    end

    def set_character
      @character = Current.user.accessible_characters.find(params[:character_id])
    end

    def require_game_master(alert: "Only the Game Master can perform this action.")
      return true if @party.game_master?(Current.user)

      redirect_to @party, alert: alert, status: :see_other
      false
    end

    def require_character_manager(fallback: @character, alert: "You can only modify your own character.")
      return true if @character.manageable_by?(Current.user)

      redirect_back_or_to fallback, alert: alert, status: :see_other
      false
    end
end
