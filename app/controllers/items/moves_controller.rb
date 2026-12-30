class Items::MovesController < ApplicationController
  before_action :set_item

  def edit
    if @item.pack_bound?
      redirect_back_or_to @item.party, alert: "#{@item.entry_label} cannot be moved"
    elsif @item.installed_cyberware?
      redirect_back_or_to @item.party, alert: "Uninstall cyberware to move it out of Installed Cyberware"
    elsif @item.active? && !@item.manageable_by?(Current.user)
      redirect_back_or_to @item.party,
                        alert: "You can only move items from your own character's inventory or shared storage.",
                        status: :see_other
    end
  end

  def update
    if @item.pack_bound?
      return render_move_error("#{@item.entry_label} cannot be moved.")
    end

    if @item.installed_cyberware?
      return render_move_error("Uninstall cyberware to move it out of Installed Cyberware.")
    end

    if @item.active? && !@item.manageable_by?(Current.user)
      return render_move_error("You can only move items from your own character's inventory or shared storage.")
    end

    target_container = @item.party.all_containers.find_by(id: params[:container_id])
    if target_container.nil?
      return render_move_error("Please select a destination container.")
    end

    if target_container.character_cyberware?
      owner = target_container.owner
      unless owner.cyberware_manageable_by?(Current.user) && @item.container_id == owner.pack.id
        return render_move_error("Only the character's player or Game Master can install cyberware from their inventory.")
      end
    end

    if @item.trashed? && !@item.party.game_master?(Current.user)
      allowed = target_container.party_storage? ||
        (target_container.character_pack? && target_container.owner.assigned_to?(Current.user))
      unless allowed
        return render_move_error("You can only move trashed items to your character's inventory or shared storage.")
      end
    end

    slot_position = params[:slot_position]
    petty = params[:petty]
    if @item.active? && target_container.character_pack? && !target_container.manageable_by?(Current.user)
      slot_position = nil
      petty = nil
    end

    @item.move_to!(
      target_container: target_container,
      slot_position: slot_position,
      petty: petty
    )

    respond_to do |format|
      format.html { redirect_to @item.party, status: :see_other }
      format.json { head :ok }
    end
  rescue ActiveRecord::RecordInvalid, ActiveRecord::StaleObjectError => e
    message = e.respond_to?(:record) && e.record ? e.record.errors.full_messages.to_sentence : "Item was updated by someone else. Please try again."
    render_move_error(message)
  end

  private
    def set_item
      @item = Current.user.accessible_items.includes(container: :owner).find(params[:item_id])
    end

    def render_move_error(message)
      respond_to do |format|
        format.html do
          if turbo_frame_request?
            @item.reload
            flash.now[:alert] = message
            render :edit, status: :unprocessable_entity
          else
            redirect_to @item.party, alert: message, status: :see_other
          end
        end
        format.json { render json: { error: message }, status: :unprocessable_entity }
      end
    end
end
