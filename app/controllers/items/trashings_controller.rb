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
    @item = Current.user.accessible_items.find(params[:item_id])
    @item.restore!
    redirect_back_or_to @item.party, status: :see_other
  rescue ActiveRecord::RecordInvalid => e
    redirect_back_or_to @item.party, alert: e.record.errors.full_messages.to_sentence, status: :see_other
  end
end
