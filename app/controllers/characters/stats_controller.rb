class Characters::StatsController < ApplicationController
  def update
    @character = Current.user.accessible_characters.find(params[:character_id])
    @character.adjust_stat!(params[:name], params[:delta])
    redirect_back_or_to @character
  rescue ArgumentError, ActiveRecord::RecordInvalid => e
    redirect_back_or_to @character, alert: e.message
  end
end
