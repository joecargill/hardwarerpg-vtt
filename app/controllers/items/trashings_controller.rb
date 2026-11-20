class Items::TrashingsController < ApplicationController
  def create
    @item = Item.find(params[:item_id])
    @item.trash!

    respond_to do |format|
      format.html { redirect_to @item.party, status: :see_other }
      format.json { head :ok }
    end
  end

  def destroy
    @item = Item.find(params[:item_id])
    @item.restore!
    redirect_to @item.party, status: :see_other
  rescue ActiveRecord::RecordInvalid => e
    redirect_to @item.party, alert: e.record.errors.full_messages.to_sentence, status: :see_other
  end
end
