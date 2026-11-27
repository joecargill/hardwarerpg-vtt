class Characters::AssignmentsController < ApplicationController
  before_action :set_character

  def create
    @character.adopt_by!(Current.user)
    redirect_back_or_to @character.party, notice: "You adopted #{@character.name}."
  rescue ActiveRecord::RecordInvalid => e
    redirect_back_or_to @character.party, alert: e.record.errors.full_messages.to_sentence
  end

  def destroy
    if @character.assigned_to?(Current.user) || @character.party.game_master?(Current.user)
      @character.unassign!
      if turbo_frame_request?
        redirect_to party_management_path(@character.party), status: :see_other
      else
        redirect_back_or_to @character.party, notice: "#{@character.name} is now unassigned.", status: :see_other
      end
    else
      redirect_back_or_to @character.party, alert: "You cannot unassign this character.", status: :see_other
    end
  end

  private
    def set_character
      @character = Current.user.accessible_characters.includes(:party).find(params[:character_id])
    end
end
