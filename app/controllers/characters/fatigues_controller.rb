class Characters::FatiguesController < ApplicationController
  before_action :set_character

  def create
    @character.add_fatigue!
    redirect_back_or_to @character
  rescue ActiveRecord::RecordInvalid => e
    redirect_back_or_to @character, alert: e.record.errors.full_messages.to_sentence
  end

  def destroy
    @character.remove_fatigue!(params[:id])
    redirect_back_or_to @character, status: :see_other
  end

  private
    def set_character
      @character = Current.user.accessible_characters.find(params[:character_id])
    end
end
