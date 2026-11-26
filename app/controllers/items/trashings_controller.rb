class Items::TrashingsController < ApplicationController
  def create
    @item = Current.user.accessible_items.find(params[:item_id])
    @item.trash!

    respond_to do |format|
      format.html { redirect_back_or_to @item.party, status: :see_other }
      format.json { head :ok }
    end
  end

  def destroy
    @item = Current.user.accessible_items.includes(:item_tags, container: :owner).find(params[:item_id])
    @item.restore!
    redirect_back_or_to @item.party, status: :see_other
  rescue ActiveRecord::RecordInvalid => e
    message = e.record.errors.full_messages.to_sentence

    if turbo_frame_request?
      @item.reload
      flash.now[:alert] = message
      render "items/show", status: :unprocessable_entity
    else
      redirect_back_or_to @item.party, alert: message, status: :see_other
    end
  end
end
