class Characters::StatsController < ApplicationController
  def update
    @character = Current.user.accessible_characters.find(params[:character_id])
    unless @character.manageable_by?(Current.user)
      return redirect_back_or_to @character, alert: "You can only modify your own character.", status: :see_other
    end

    @character.adjust_stat!(params[:name], params[:delta])
    redirect_back_or_to @character
  rescue ArgumentError, ActiveRecord::RecordInvalid => e
    redirect_back_or_to @character, alert: e.message
  end
end
