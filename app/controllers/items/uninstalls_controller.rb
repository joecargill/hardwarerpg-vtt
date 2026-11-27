class Items::UninstallsController < ApplicationController
  before_action :set_item
  before_action :require_uninstallable

  def new
  end

  def create
    owner = @item.container.owner
    target_container = [ owner.pack, *@item.party.containers ].compact.find do |container|
      container.id == params[:container_id].to_i
    end

    if target_container.nil?
      return render_uninstall_error("Please select a destination container.")
    end

    @item.move_to!(target_container: target_container)
    redirect_to character_path(owner), status: :see_other
  rescue ActiveRecord::RecordInvalid, ActiveRecord::StaleObjectError => e
    message = e.respond_to?(:record) && e.record ? e.record.errors.full_messages.to_sentence : "Item was updated by someone else. Please try again."
    render_uninstall_error(message)
  end

  private
    def set_item
      @item = Current.user.accessible_items.includes(container: :owner).find(params[:item_id])
    end

    def require_uninstallable
      unless @item.installed_cyberware?
        return redirect_back_or_to @item.party, alert: "Only installed cyberware can be uninstalled.", status: :see_other
      end

      unless @item.container.owner.cyberware_manageable_by?(Current.user)
        redirect_back_or_to character_path(@item.container.owner),
                            alert: "Only the character's player or Game Master can uninstall cyberware.",
                            status: :see_other
      end
    end

    def render_uninstall_error(message)
      if turbo_frame_request?
        @item.reload
        flash.now[:alert] = message
        render :new, status: :unprocessable_entity
      else
        redirect_to character_path(@item.container.owner), alert: message, status: :see_other
      end
    end
end
