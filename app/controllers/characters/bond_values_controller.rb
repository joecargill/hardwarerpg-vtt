class Characters::BondValuesController < ApplicationController
  include PartyAuthorization

  before_action :set_character
  before_action :require_character_manager

  def update
    bond = @character.character_bonds.find(params[:bond_id])
    bond.adjust!(params[:delta])
    redirect_back_or_to @character
  rescue ArgumentError, ActiveRecord::RecordInvalid => e
    redirect_back_or_to @character, alert: e.message
  end
end
