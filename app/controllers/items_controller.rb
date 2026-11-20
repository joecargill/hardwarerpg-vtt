class ItemsController < ApplicationController
  def create
    @container = Container.find(params[:container_id])
    @container.add_item!(
      name: item_params[:name],
      slot_position: item_params[:slot_position],
      petty: item_params[:petty]
    )
    redirect_to @container.party
  rescue ActiveRecord::RecordInvalid => e
    redirect_to @container.party, alert: e.record.errors.full_messages.to_sentence
  end

  def update
    @item = Item.find(params[:id])
    if @item.update(item_params.slice(:name))
      redirect_to @item.party
    else
      redirect_to @item.party, alert: @item.errors.full_messages.to_sentence
    end
  end

  def destroy
    @item = Item.find(params[:id])
    party = @item.party
    @item.destroy!
    redirect_to party, status: :see_other
  end

  private
    def item_params
      params.require(:item).permit(:name, :slot_position, :petty)
    end
end
