class Characters::NotesController < ApplicationController
  include PartyAuthorization

  before_action :set_character
  before_action :require_character_manager

  def update
    if @character.update(notes_params)
      respond_to do |format|
        format.json { render json: { saved: true, notes: @character.notes.to_s }, status: :ok }
        format.html { redirect_back_or_to @character }
      end
    else
      message = @character.errors.full_messages.to_sentence
      respond_to do |format|
        format.json { render json: { error: message }, status: :unprocessable_entity }
        format.html { redirect_back_or_to @character, alert: message }
      end
    end
  end

  private
    def notes_params
      params.require(:character).permit(:notes)
    end
end
