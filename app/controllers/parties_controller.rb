class PartiesController < ApplicationController
  def index
    @memberships = Current.user.party_memberships
                          .includes(
                            party: [
                              :containers,
                              { characters: [ :user, { pack: :items }, { installed_cyberware: :items } ] }
                            ]
                          )
                          .joins(:party)
                          .order("parties.created_at DESC, parties.id DESC")
    @party = Party.new
  end

  def show
    @party = Current.user.parties.includes(
      :party_memberships,
      :party_invites,
      characters: [
        :user,
        { pack: { items: :item_tags } },
        { installed_cyberware: { items: :item_tags } }
      ],
      containers: { items: :item_tags }
    ).find(params[:id])
    @membership = @party.membership_for(Current.user)
    @active_invite = @party.active_invite if @membership.game_master?
    @trashed_count = @party.items.trashed.count
  end

  def create
    if Current.user.demo?
      return redirect_to(parties_path, alert: "Demo accounts cannot create new parties.", status: :see_other)
    end

    @party = Party.create_with_game_master(user: Current.user, **party_params.to_h.symbolize_keys)
    if @party.persisted?
      redirect_to @party
    else
      redirect_to parties_path, alert: @party.errors.full_messages.to_sentence
    end
  end

  def update
    @party = Current.user.parties.find(params[:id])
    unless @party.game_master?(Current.user)
      return redirect_to(@party, alert: "Only the Game Master can rename this party.", status: :see_other)
    end

    if @party.update(party_update_params)
      if turbo_frame_request?
        redirect_to party_management_path(@party), status: :see_other
      else
        redirect_to @party
      end
    elsif turbo_frame_request?
      @characters = @party.characters.includes(:user)
      @memberships = @party.party_memberships.includes(:user).order(:role, :created_at)
      render "parties/managements/show", status: :unprocessable_entity
    else
      redirect_to @party, alert: @party.errors.full_messages.to_sentence
    end
  end

  private
    def party_params
      params.require(:party).permit(:name, :gold)
    end

    def party_update_params
      params.require(:party).permit(:name)
    end
end
