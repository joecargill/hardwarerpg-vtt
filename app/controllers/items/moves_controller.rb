class Items::MovesController < ApplicationController
  before_action :set_item

  def edit
    if @item.condition?
      redirect_back_or_to @item.party, alert: "#{@item.condition_label} cannot be moved"
    end
  end

  def update
    target_container = @item.party.all_containers.find_by(id: params[:container_id])
    if target_container.nil?
      return render_move_error("Please select a destination container.")
    end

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
