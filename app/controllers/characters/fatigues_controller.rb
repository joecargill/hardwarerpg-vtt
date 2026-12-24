class Characters::FatiguesController < ApplicationController
  include CharacterCardRefresh

  before_action :set_character
  before_action :require_character_manager, except: :show

  def show
    @fatigue = @character.pack.items.active.fatigues.includes(container: :owner).find(params[:id])
  end

  def create
    @character.add_fatigue!
    respond_to_character_card_change
  rescue ActiveRecord::RecordInvalid => e
    redirect_back_or_to @character, alert: e.record.errors.full_messages.to_sentence
  end

  def destroy
    @character.remove_fatigue!(params[:id])
    respond_to_character_card_change(html_status: :see_other)
  end
end
