class Characters::GoldsController < ApplicationController
  before_action :set_character
  before_action :require_character_manager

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

    def require_character_manager
      return if @character.manageable_by?(Current.user)

      redirect_back_or_to @character.party, alert: "You can only modify your own character.", status: :see_other
    end
end
