class Characters::GoldsController < ApplicationController
  before_action :set_character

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

  private
    def set_character
      @character = Current.user.accessible_characters.find(params[:character_id])
    end
end
