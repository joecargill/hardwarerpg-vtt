class Parties::InvitesController < ApplicationController
  before_action :set_party
  before_action :require_game_master

  def create
    @party.generate_invite!(created_by: Current.user)
    redirect_to @party, notice: "Party invite link generated."
  end

  def destroy
    @party.revoke_active_invite!
    redirect_to @party, notice: "Party invite link revoked.", status: :see_other
  end

  private
    def set_party
      @party = Current.user.parties.find(params[:party_id])
    end

    def require_game_master
      return if @party.game_master?(Current.user)

      redirect_to @party, alert: "Only the Game Master can manage party invites.", status: :see_other
    end
end
