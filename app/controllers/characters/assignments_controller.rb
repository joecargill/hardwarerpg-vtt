class Characters::AssignmentsController < ApplicationController
  before_action :set_character
  before_action :require_game_master!, only: %i[ new create ]

  def new
    @players = @character.party.party_memberships.where(role: :player).includes(:user).map(&:user)
      .sort_by { |user| user.display_name.downcase }
  end

  def create
    player = @character.party.users.find_by(id: params[:user_id])
    if player.blank?
      @players = @character.party.party_memberships.where(role: :player).includes(:user).map(&:user)
        .sort_by { |user| user.display_name.downcase }
      @character.errors.add(:base, "Select a player to assign")
      return render :new, status: :unprocessable_entity
    end

    @character.assign_to!(player)
    if turbo_frame_request?
      redirect_to party_management_path(@character.party), status: :see_other
    else
      redirect_back_or_to @character.party, notice: "#{@character.name} assigned to #{player.display_name}."
    end
  rescue ActiveRecord::RecordInvalid => e
    if turbo_frame_request?
      @players = @character.party.party_memberships.where(role: :player).includes(:user).map(&:user)
        .sort_by { |user| user.display_name.downcase }
      render :new, status: :unprocessable_entity
    else
      redirect_back_or_to @character.party, alert: e.record.errors.full_messages.to_sentence
    end
  end

  def destroy
    if @character.assigned_to?(Current.user) || @character.party.game_master?(Current.user)
      @character.unassign!
      if turbo_frame_request?
        redirect_to party_management_path(@character.party), status: :see_other
      else
        redirect_back_or_to @character.party, notice: "#{@character.name} is now unassigned.", status: :see_other
      end
    else
      redirect_back_or_to @character.party, alert: "You cannot unassign this character.", status: :see_other
    end
  end

  private
    def set_character
      @character = Current.user.accessible_characters.includes(:party).find(params[:character_id])
    end

    def require_game_master!
      return if @character.party.game_master?(Current.user)

      redirect_back_or_to @character.party, alert: "Only the Game Master can assign characters.", status: :see_other
    end
end
