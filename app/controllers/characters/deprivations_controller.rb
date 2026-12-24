class Characters::DeprivationsController < ApplicationController
  include CharacterCardRefresh

  before_action :set_character
  before_action :require_character_manager

  def create
    @character.deprive!
    respond_to_character_card_change
  end

  def destroy
    @character.undeprive!
    respond_to_character_card_change(html_status: :see_other)
  end
end
