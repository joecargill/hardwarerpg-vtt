class Characters::CyberwareInstallationsController < ApplicationController
  before_action :set_character
  before_action :require_cyberware_manager

  def new
    @sources = @character.installable_cyberware_sources
    @selected_item_ids = []
  end

  def create
    selected_ids = requested_item_ids
    if selected_ids.empty?
      return render_install_error("Please select at least one cyberware item to install.")
    end

    allowed_container_ids = [ @character.pack.id, *@character.party.containers.pluck(:id) ]
    items_by_id = Item.active
                      .where(container_id: allowed_container_ids, item_category: "cyberware", id: selected_ids)
                      .index_by(&:id)
    items = selected_ids.filter_map { |id| items_by_id[id] }

    if items.empty?
      return render_install_error("Please select at least one cyberware item to install.")
    end

    if items.size != selected_ids.size
      return render_install_error("One or more selected cyberware items are no longer available.", selected_ids: items.map(&:id))
    end

    @character.install_cyberware!(items)
    redirect_to character_path(@character), status: :see_other
  rescue ActiveRecord::RecordInvalid, ActiveRecord::StaleObjectError => e
    message = e.respond_to?(:record) && e.record ? e.record.errors.full_messages.to_sentence : "Item was updated by someone else. Please try again."
    render_install_error(message, selected_ids: selected_ids)
  end

  private
    def requested_item_ids
      raw_ids = params[:item_ids].presence || Array(params[:item_id].presence)
      Array(raw_ids).filter_map { |id| Integer(id.to_s, 10) rescue nil }.select(&:positive?).uniq
    end

    def set_character
      @character = Current.user.accessible_characters
                          .includes(:party, pack: :items, installed_cyberware: :items)
                          .find(params[:character_id])
    end

    def require_cyberware_manager
      return if @character.cyberware_manageable_by?(Current.user)

      redirect_to character_path(@character),
                  alert: "Only the character's player or Game Master can install cyberware.",
                  status: :see_other
    end

    def render_install_error(message, selected_ids: [])
      if turbo_frame_request?
        @sources = @character.installable_cyberware_sources
        @selected_item_ids = selected_ids
        flash.now[:alert] = message
        render :new, status: :unprocessable_entity
      else
        redirect_to character_path(@character), alert: message, status: :see_other
      end
    end
end
