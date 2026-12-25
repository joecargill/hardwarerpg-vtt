class Characters::DeprivationsController < ApplicationController
  before_action :set_character
  before_action :require_character_manager

  def create
    @character.deprive!
    redirect_back_or_to @character
  end

  def destroy
    @character.undeprive!
    redirect_back_or_to @character, status: :see_other
  end

  private
    def set_character
      @character = Current.user.accessible_characters.find(params[:character_id])
    end

    def require_character_manager
      return if @character.manageable_by?(Current.user)

      redirect_back_or_to @character, alert: "You can only modify your own character.", status: :see_other
    end
end
