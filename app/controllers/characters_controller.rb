class CharactersController < ApplicationController
  before_action :set_party

  def create
    @character = @party.characters.new(character_params)
    if @character.save
      redirect_to @party
    else
      redirect_to @party, alert: @character.errors.full_messages.to_sentence
    end
  end

  def destroy
    @character = @party.characters.find(params[:id])
    @character.destroy!
    redirect_to @party
  end

  private
    def set_party
      @party = Party.find(params[:party_id])
    end

    def character_params
      params.require(:character).permit(:name, :gold)
    end
end
