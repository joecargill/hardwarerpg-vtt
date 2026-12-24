module CharacterCardRefresh
  extend ActiveSupport::Concern

  private
    def set_character
      @character = Current.user.accessible_characters.find(params[:character_id])
    end

    def require_character_manager
      return if @character.manageable_by?(Current.user)

      redirect_back_or_to @character, alert: "You can only modify your own character.", status: :see_other
    end

    def respond_to_character_card_change(html_status: :found)
      respond_to do |format|
        format.turbo_stream do
          @character = Character.includes(
            :user,
            party: :party_memberships,
            pack: { items: :item_tags },
            installed_cyberware: { items: :item_tags }
          ).find(@character.id)
          @membership = @character.party.membership_for(Current.user)
          @on_character_sheet = character_sheet_request?
          @trashed_count = @character.party.items.trashed.count if @on_character_sheet
          render "characters/conditions/character_card"
        end
        format.html { redirect_back_or_to @character, status: html_status }
      end
    end

    def character_sheet_request?
      return false if request.referer.blank?

      URI.parse(request.referer).path == character_path(@character)
    rescue URI::InvalidURIError
      false
    end
end
