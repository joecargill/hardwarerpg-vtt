class ContainersController < ApplicationController
  before_action :set_party
  before_action :set_container, only: %i[ edit update destroy ]

  def new
    preset_key = params[:preset].to_s
    if Container::PRESETS.key?(preset_key)
      preset = Container::PRESETS.fetch(preset_key)
      @container = @party.containers.new(
        name: preset[:name],
        capacity: preset[:capacity],
        kind: preset_key
      )
    else
      @container = @party.containers.new(capacity: 8, kind: "custom")
    end
  end

  def create
    if params[:preset].present? && Container::PRESETS.key?(params[:preset])
      @party.create_container_from_preset!(params[:preset])
      redirect_to @party
    else
      next_position = (@party.containers.maximum(:position) || -1) + 1
      kind = Container::PRESETS.key?(container_params[:kind]) ? container_params[:kind] : "custom"
      @container = @party.containers.new(
        name: container_params[:name],
        capacity: container_params[:capacity],
        party: @party,
        kind: kind,
        position: next_position
      )

      if @container.save
        redirect_to @party
      elsif turbo_frame_request?
        render :new, status: :unprocessable_entity
      else
        redirect_to @party, alert: @container.errors.full_messages.to_sentence
      end
    end
  rescue ActiveRecord::RecordInvalid => e
    redirect_to @party, alert: e.record.errors.full_messages.to_sentence
  end

  def edit
  end

  def update
    @container.update_details!(
      name: container_params[:name],
      capacity: container_params[:capacity]
    )
    redirect_to @party
  rescue ActiveRecord::RecordInvalid
    if turbo_frame_request?
      render :edit, status: :unprocessable_entity
    else
      redirect_to @party, alert: @container.errors.full_messages.to_sentence
    end
  end

  def destroy
    @container.destroy_and_trash_items!
    redirect_to @party, status: :see_other
  end

  private
    def set_party
      @party = Current.user.parties.find(params[:party_id])
    end

    def set_container
      @container = @party.containers.find(params[:id])
    end

    def container_params
      params.require(:container).permit(:name, :capacity, :kind)
    end
end
