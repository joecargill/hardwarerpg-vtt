class Parties::ManagementsController < ApplicationController
  before_action :set_party

  def show
    @characters = @party.characters.includes(:user)
    @memberships = @party.party_memberships.includes(:user).order(:role, :created_at)
  end

  private
    def set_party
      @party = Current.user.parties.find(params[:party_id])
    end
end
