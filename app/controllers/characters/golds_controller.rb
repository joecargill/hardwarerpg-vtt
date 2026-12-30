class Characters::GoldsController < ApplicationController
  include PartyAuthorization

  before_action :set_character
  before_action -> { require_character_manager(fallback: @character.party) }

  def edit
  end

  def update
    @character.update_gold!(
      gold: params[:gold],
      delta: params[:delta],
      amount: params[:amount],
      operation: params[:operation]
    )

    redirect_back_or_to @character.party
  end
end
