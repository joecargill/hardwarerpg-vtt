class ItemsController < ApplicationController
  def create
    @container = Current.user.accessible_containers.find(params[:container_id])
    @container.add_item!(
      name: item_params[:name],
      slot_position: item_params[:slot_position],
      petty: item_params[:petty],
      bulky: item_params[:bulky]
    )
    redirect_back_or_to @container.party
  rescue ActiveRecord::RecordInvalid => e
    redirect_back_or_to @container.party, alert: e.record.errors.full_messages.to_sentence
  end

  def update
    @item = Current.user.accessible_items.find(params[:id])
    @item.update_details!(name: item_params[:name], bulky: item_params[:bulky])
    redirect_back_or_to @item.party
  rescue ActiveRecord::RecordInvalid => e
    redirect_back_or_to @item.party, alert: e.record.errors.full_messages.to_sentence
  end

  def destroy
    @item = Current.user.accessible_items.find(params[:id])
    party = @item.party
    @item.destroy!
    redirect_back_or_to party, status: :see_other
  end

  private
    def item_params
      params.require(:item).permit(:name, :slot_position, :petty, :bulky)
    end
end
