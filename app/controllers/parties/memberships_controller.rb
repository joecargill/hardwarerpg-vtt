class Parties::MembershipsController < ApplicationController
  include PartyAuthorization

  before_action :set_party
  before_action -> { require_game_master(alert: "Only the Game Master can manage party members.") }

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
end
