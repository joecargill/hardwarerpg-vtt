class Items::TrashingsController < ApplicationController
  def create
    @item = Current.user.accessible_items.includes(container: :owner).find(params[:item_id])
    unless @item.manageable_by?(Current.user)
      message = "You can only delete items in your own character's inventory or shared storage."
      return respond_to do |format|
        format.html { redirect_back_or_to @item.party, alert: message, status: :see_other }
        format.json { render json: { error: message }, status: :forbidden }
      end
    end

    @item.trash!

    respond_to do |format|
      format.html { redirect_back_or_to @item.party, status: :see_other }
      format.json { head :ok }
    end
  end

  def destroy
    @item = Current.user.accessible_items.includes(:item_tags, container: :owner).find(params[:item_id])
    if params[:character_id].present?
      @context_character = @item.party.characters.find(params[:character_id])
      unless @context_character.manageable_by?(Current.user)
        return redirect_back_or_to @context_character,
                                  alert: "You can only take trashed items for your own character.",
                                  status: :see_other
      end

      @item.move_to!(target_container: @context_character.pack)
      redirect_to character_path(@context_character), status: :see_other
    else
      unless @item.party.game_master?(Current.user) || @item.container.nil? || @item.container.manageable_by?(Current.user)
        return redirect_back_or_to @item.party,
                                  alert: "You can only restore trashed items to your own character's inventory or shared storage.",
                                  status: :see_other
      end

      @item.restore!(for_user: Current.user)
      redirect_back_or_to @item.party, status: :see_other
    end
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
