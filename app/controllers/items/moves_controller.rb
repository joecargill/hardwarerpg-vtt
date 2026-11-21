class Items::MovesController < ApplicationController
  def update
    @item = Current.user.accessible_items.find(params[:item_id])
    target_container = @item.party.all_containers.find(params[:container_id])

    @item.move_to!(
      target_container: target_container,
      slot_position: params[:slot_position],
      petty: params[:petty]
    )

    respond_to do |format|
      format.html { redirect_to @item.party, status: :see_other }
      format.json { head :ok }
    end
  rescue ActiveRecord::RecordInvalid, ActiveRecord::StaleObjectError => e
    message = e.respond_to?(:record) && e.record ? e.record.errors.full_messages.to_sentence : "Item was updated by someone else. Please try again."

    respond_to do |format|
      format.html { redirect_to @item.party, alert: message, status: :see_other }
      format.json { render json: { error: message }, status: :unprocessable_entity }
    end
  end
end
