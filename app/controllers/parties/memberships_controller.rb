class Parties::MembershipsController < ApplicationController
  before_action :set_party
  before_action :require_game_master

  def destroy
    membership = @party.party_memberships.find(params[:id])
    @party.remove_player!(membership)

    if turbo_frame_request?
      redirect_to party_management_path(@party), status: :see_other
    else
      redirect_to @party, status: :see_other
    end
  rescue ArgumentError => e
    redirect_to @party, alert: e.message, status: :see_other
  end

  private
    def set_party
      @party = Current.user.parties.find(params[:party_id])
    end

    def require_game_master
      return if @party.game_master?(Current.user)

      redirect_to @party, alert: "Only the Game Master can manage party members.", status: :see_other
    end
end
