class Characters::CyberwareInstallationsController < ApplicationController
  before_action :set_character
  before_action :require_cyberware_manager

  def new
    @sources = @character.installable_cyberware_sources
  end

  def create
    allowed_container_ids = [ @character.pack.id, *@character.party.containers.pluck(:id) ]
    item = Item.active
               .where(container_id: allowed_container_ids, item_category: "cyberware")
               .find_by(id: params[:item_id])

    if item.nil?
      return render_install_error("Please select a cyberware item to install.")
    end

    item.move_to!(target_container: @character.installed_cyberware)
    redirect_to character_path(@character), status: :see_other
  rescue ActiveRecord::RecordInvalid, ActiveRecord::StaleObjectError => e
    message = e.respond_to?(:record) && e.record ? e.record.errors.full_messages.to_sentence : "Item was updated by someone else. Please try again."
    render_install_error(message)
  end

  private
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

    def render_install_error(message)
      if turbo_frame_request?
        @sources = @character.installable_cyberware_sources
        flash.now[:alert] = message
        render :new, status: :unprocessable_entity
      else
        redirect_to character_path(@character), alert: message, status: :see_other
      end
    end
end
