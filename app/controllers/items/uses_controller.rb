class Items::UsesController < ApplicationController
  def update
    @item = Current.user.accessible_items.includes(:item_tags, container: :owner).find(params[:item_id])
    @item.adjust_uses!(params[:delta])

    if turbo_frame_request?
      render "items/show"
    else
      redirect_back_or_to @item.party
    end
  rescue ActiveRecord::RecordInvalid => e
    redirect_back_or_to @item.party, alert: e.record.errors.full_messages.to_sentence
  end
end
