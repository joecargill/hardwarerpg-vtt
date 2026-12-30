class Characters::TraitsController < ApplicationController
  include PartyAuthorization

  before_action :set_character
  before_action :require_character_manager

  def edit
  end

  def update
    if @character.update(traits_params)
      redirect_to @character, notice: "Traits updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def traits_params
      params.require(:character).permit(
        *Character::Traits::TRAITS,
        character_traits_attributes: %i[ id value position _destroy ]
      )
    end
end
