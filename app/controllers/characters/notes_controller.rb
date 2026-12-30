class Characters::NotesController < ApplicationController
  include PartyAuthorization

  before_action :set_character
  before_action :require_character_manager

  def edit
  end

  def update
    if @character.update(notes_params)
      redirect_to @character, notice: "Notes updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def notes_params
      params.require(:character).permit(:notes)
    end
end
