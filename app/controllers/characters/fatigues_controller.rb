class Characters::FatiguesController < ApplicationController
  before_action :set_character
  before_action :require_character_manager, except: :show

  def show
    @fatigue = @character.pack.items.active.fatigues.includes(container: :owner).find(params[:id])
  end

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

    def require_character_manager
      return if @character.manageable_by?(Current.user)

      redirect_back_or_to @character, alert: "You can only modify your own character.", status: :see_other
    end
end
