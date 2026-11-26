class ContainersController < ApplicationController
  before_action :set_party

  def new
    @container = @party.containers.new(capacity: 8, kind: "custom")
  end

  def create
    if params[:preset].present? && Container::PRESETS.key?(params[:preset])
      @party.create_container_from_preset!(params[:preset])
      redirect_to @party
    else
      next_position = (@party.containers.maximum(:position) || -1) + 1
      @container = @party.containers.new(
        container_params.merge(party: @party, kind: "custom", position: next_position)
      )

      if @container.save
        redirect_to @party
      elsif turbo_frame_request?
        render :new, status: :unprocessable_entity
      else
        redirect_to @party, alert: @container.errors.full_messages.to_sentence
      end
    end
  end

  def destroy
    @container = @party.containers.find(params[:id])
    @container.destroy!
    redirect_to @party, status: :see_other
  end

  private
    def set_party
      @party = Current.user.parties.find(params[:party_id])
    end

    def container_params
      params.require(:container).permit(:name, :capacity)
    end
end
