class Characters::RestsController < ApplicationController
  include CharacterCardRefresh

  before_action :set_character
  before_action :require_character_manager

  def create
    cleared = @character.rest!
    notice = cleared.positive? ? "Cleared #{cleared} Fatigue." : "Rested — no Fatigue to clear."
    redirect_to @character, notice: notice, status: :see_other
  end
end
