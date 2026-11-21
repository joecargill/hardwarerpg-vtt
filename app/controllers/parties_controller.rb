class PartiesController < ApplicationController
  def index
    @memberships = Current.user.party_memberships
                          .includes(party: { characters: :user })
                          .joins(:party)
                          .order("parties.created_at DESC, parties.id DESC")
    @party = Party.new
  end

  def show
    @party = Current.user.parties.includes(
      :party_memberships,
      :party_invites,
      characters: [ :user, { pack: { items: :item_tags } } ],
      containers: { items: :item_tags }
    ).find(params[:id])
    @membership = @party.membership_for(Current.user)
    @active_invite = @party.active_invite if @membership.game_master?
    @trashed_items = @party.trashed_items
  end

  def create
    @party = Party.create_with_game_master(user: Current.user, **party_params.to_h.symbolize_keys)
    if @party.persisted?
      redirect_to @party
    else
      redirect_to parties_path, alert: @party.errors.full_messages.to_sentence
    end
  end

  private
    def party_params
      params.require(:party).permit(:name, :gold)
    end
end
