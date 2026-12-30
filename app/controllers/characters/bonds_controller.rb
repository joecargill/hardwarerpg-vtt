class Characters::BondsController < ApplicationController
  include PartyAuthorization

  before_action :set_character
  before_action :require_character_manager

  def edit
  end

  def update
    if @character.update(bonds_params)
      redirect_to @character, notice: "Bonds updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def bonds_params
      params.fetch(:character, {}).permit(
        character_bonds_attributes: %i[ id description position _destroy ]
      )
    end
end
