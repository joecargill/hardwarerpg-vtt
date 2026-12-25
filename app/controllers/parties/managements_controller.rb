class Parties::ManagementsController < ApplicationController
  include PartyAuthorization

  before_action :set_party

  def show
    @characters = @party.characters.includes(:user)
    @memberships = @party.party_memberships.includes(:user).order(:role, :created_at)
  end
end
