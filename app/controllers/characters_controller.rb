class CharactersController < ApplicationController
  PROFILE_ATTRIBUTES = %i[
    name
    body_base
    agility_base
    control_base
    stamina_max
    age
    physique
    skin
    hair
    face
    speech
    clothing
    virtue
    vice
  ].freeze

  before_action :set_party, only: %i[ new create destroy ]
  before_action :require_game_master, only: :destroy
  before_action :set_character, only: %i[ edit update ]
  before_action :require_character_manager, only: %i[ edit update ]

  def index
    @characters = Current.user.player_characters
                         .includes(:party, pack: :items, installed_cyberware: :items)
                         .order("parties.name ASC, characters.name ASC")
  end

  def show
    @character = Current.user.accessible_characters
                        .includes(
                          :user,
                          :character_traits,
                          :character_bonds,
                          :scars,
                          party: :party_memberships,
                          pack: { items: :item_tags },
                          installed_cyberware: { items: :item_tags }
                        )
                        .find(params[:id])
    @membership = @character.party.membership_for(Current.user)
    @trashed_count = @character.party.items.trashed.count
  end

  def new
    @membership = @party.membership_for(Current.user)
    @character = if params[:mode] == "generated"
      @party.build_generated_character_for(user: Current.user)
    else
      @party.build_blank_character_for(user: Current.user)
    end
  end

  def create
    @character = @party.build_character_for(user: Current.user, **create_character_params.to_h.symbolize_keys)

    if @character.save
      redirect_to @character, notice: "#{@character.name} joined #{@party.name}."
    else
      @membership = @party.membership_for(Current.user)
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @party = @character.party
    @membership = @party.membership_for(Current.user)
  end

  def update
    if @character.update_profile(update_character_params.to_h.symbolize_keys)
      redirect_to @character, notice: "#{@character.name} updated."
    else
      @party = @character.party
      @membership = @party.membership_for(Current.user)
      render :edit, status: :unprocessable_entity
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

    def set_character
      @character = Current.user.accessible_characters
                          .includes(:character_traits, :character_bonds, :installed_cyberware, party: :party_memberships)
                          .find(params[:id])
    end

    def require_game_master
      return if @party.game_master?(Current.user)

      redirect_to @party, alert: "Only the Game Master can remove characters.", status: :see_other
    end

    def require_character_manager
      return if @character.manageable_by?(Current.user)

      redirect_to @character, alert: "You can only modify your own character.", status: :see_other
    end

    def create_character_params
      params.require(:character).permit(
        *PROFILE_ATTRIBUTES,
        :gold,
        character_traits_attributes: %i[ id value position _destroy ],
        character_bonds_attributes: %i[ id description position _destroy ]
      )
    end

    def update_character_params
      params.require(:character).permit(
        *PROFILE_ATTRIBUTES,
        character_traits_attributes: %i[ id value position _destroy ],
        character_bonds_attributes: %i[ id description position _destroy ]
      )
    end
end
