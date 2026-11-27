class Items::EquippingsController < ApplicationController
  def update
    @item = Current.user.accessible_items.includes(:item_tags, container: :owner).find(params[:item_id])
    unless @item.manageable_by?(Current.user)
      return redirect_back_or_to @item.party,
                                alert: "You can only equip items in your own character's inventory or shared storage.",
                                status: :see_other
    end

    @item.set_equipped!(params[:equipped])

    if turbo_frame_request?
      render "items/show"
    else
      redirect_back_or_to @item.party
    end
  rescue ActiveRecord::RecordInvalid => e
    redirect_back_or_to @item.party, alert: e.record.errors.full_messages.to_sentence
  end
end
