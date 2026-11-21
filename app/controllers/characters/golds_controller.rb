class Characters::GoldsController < ApplicationController
  def update
    @character = Current.user.accessible_characters.find(params[:character_id])

    if params[:delta].present?
      @character.adjust_gold!(params[:delta])
    else
      @character.set_gold!(params[:gold])
    end

    redirect_back_or_to @character.party
  end
end
