class CharactersController < ApplicationController
  before_action :set_party, only: %i[ create destroy ]

  def show
    @character = Character.includes(:party, pack: :items).find(params[:id])
  end

  def create
    @character = @party.characters.new(Character.roll_stats.merge(character_params))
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
