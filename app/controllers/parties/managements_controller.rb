class Parties::ManagementsController < ApplicationController
  before_action :set_party
  before_action :require_game_master

  def show
    @characters = @party.characters.includes(:user)
    @memberships = @party.party_memberships.includes(:user).order(:role, :created_at)
  end

  private
    def set_party
      @party = Current.user.parties.find(params[:party_id])
    end

    def require_game_master
      return if @party.game_master?(Current.user)

      redirect_to @party, alert: "Only the Game Master can manage this party.", status: :see_other
    end
end
