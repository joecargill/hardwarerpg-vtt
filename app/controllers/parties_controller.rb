class PartiesController < ApplicationController
  def index
    if (party = Party.order(:id).first)
      redirect_to party
    else
      @party = Party.new
    end
  end

  def show
    @parties = Party.order(:id)
    @party = Party.includes(
      characters: { pack: :items },
      containers: :items
    ).find(params[:id])
    @trashed_items = @party.trashed_items
  end

  def create
    @party = Party.new(party_params)
    if @party.save
      redirect_to @party
    else
      redirect_to root_path, alert: @party.errors.full_messages.to_sentence
    end
  end

  private
    def party_params
      params.require(:party).permit(:name, :gold)
    end
end
