class Parties::TrashesController < ApplicationController
  before_action :set_party
  before_action :require_game_master, only: :destroy

  def show
    @membership = @party.membership_for(Current.user)
    @context_character = @party.characters.find_by(id: params[:character_id]) if params[:character_id].present?
    @trashed_items = @party.trashed_items.to_a
  end

  def destroy
    @party.empty_trash!
    redirect_back_or_to @party, notice: "Trash emptied.", status: :see_other
  end

  private
    def set_party
      @party = Current.user.parties.find(params[:party_id])
    end

    def require_game_master
      return if @party.game_master?(Current.user)

      redirect_to @party, alert: "Only the Game Master can empty the trash.", status: :see_other
    end
end
