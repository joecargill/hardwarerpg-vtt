class CharactersController < ApplicationController
  before_action :set_party, only: %i[ create destroy ]
  before_action :require_game_master, only: :destroy

  def index
    @characters = Current.user.player_characters
                         .includes(:party, pack: :items, installed_cyberware: :items)
                         .order("parties.name ASC, characters.name ASC")
  end

  def show
    @character = Current.user.accessible_characters
                        .includes(
                          :user,
                          party: :party_memberships,
                          pack: { items: :item_tags },
                          installed_cyberware: { items: :item_tags }
                        )
                        .find(params[:id])
    @membership = @character.party.membership_for(Current.user)
    @trashed_items = @character.party.trashed_items.to_a
  end

  def create
    @character = @party.build_character_for(user: Current.user, **character_params.to_h.symbolize_keys)
    if @character.save
      redirect_to @party
    else
      redirect_to @party, alert: @character.errors.full_messages.to_sentence
    end
  end

  def destroy
    @character = @party.characters.find(params[:id])
    @character.destroy!

    if turbo_frame_request?
      redirect_to party_management_path(@party), status: :see_other
    else
      redirect_to @party, status: :see_other
    end
  end

  private
    def set_party
      @party = Current.user.parties.find(params[:party_id])
    end

    def require_game_master
      return if @party.game_master?(Current.user)

      redirect_to @party, alert: "Only the Game Master can remove characters.", status: :see_other
    end

    def character_params
      params.require(:character).permit(:name, :gold)
    end
end
