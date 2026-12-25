class Parties::InvitesController < ApplicationController
  include PartyAuthorization

  before_action :set_party
  before_action -> { require_game_master(alert: "Only the Game Master can manage party invites.") }

  def create
    @party.generate_invite!(created_by: Current.user)
    redirect_to @party, notice: "Party invite link generated."
  end

  def destroy
    @party.revoke_active_invite!
    redirect_to @party, notice: "Party invite link revoked.", status: :see_other
  end
end
