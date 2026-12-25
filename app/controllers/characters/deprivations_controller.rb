class Characters::DeprivationsController < ApplicationController
  include PartyAuthorization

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
end
