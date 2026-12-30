class Characters::GoldsController < ApplicationController
  include PartyAuthorization

  before_action :set_character
  before_action -> { require_character_manager(fallback: @character.party) }

  def edit
  end

  def update
    if params[:delta].present?
      @character.adjust_gold!(params[:delta])
    else
      @character.set_gold!(params[:gold])
    end

    redirect_back_or_to @character.party
  end
end
