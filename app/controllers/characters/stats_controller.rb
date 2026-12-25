class Characters::StatsController < ApplicationController
  include PartyAuthorization

  before_action :set_character
  before_action :require_character_manager

  def update
    @character.adjust_stat!(params[:name], params[:delta])
    redirect_back_or_to @character
  rescue ArgumentError, ActiveRecord::RecordInvalid => e
    redirect_back_or_to @character, alert: e.message
  end
end
