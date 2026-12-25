class ItemsController < ApplicationController
  def show
    @item = Current.user.accessible_items.includes(:item_tags, container: :owner).find(params[:id])
    if @item.pack_bound?
      redirect_back_or_to @item.party, alert: "#{@item.entry_label} cannot be viewed here"
    elsif params[:character_id].present?
      @context_character = @item.party.characters.find_by(id: params[:character_id])
    end
  end

  def new
    @container = Current.user.accessible_containers.find(params[:container_id])
    unless @container.manageable_by?(Current.user)
      return redirect_back_or_to @container.party,
                                alert: "You can only add items to your own character's inventory or shared storage.",
                                status: :see_other
    end

    is_petty = ActiveModel::Type::Boolean.new.cast(params[:petty]) == true && @container.supports_petty?

    @item = @container.items.build(
      party: @container.party,
      name: params[:name].to_s,
      slot_position: params[:slot_position].presence&.to_i,
      petty: is_petty,
      item_category: @container.character_cyberware? ? "cyberware" : nil,
      cyberware_utility: @container.character_cyberware?
    )
  end

  def create
    @container = Current.user.accessible_containers.find(params[:container_id])
    unless @container.manageable_by?(Current.user)
      return redirect_back_or_to @container.party,
                                alert: "You can only add items to your own character's inventory or shared storage.",
                                status: :see_other
    end

    @container.add_item!(item_params)
    redirect_back_or_to @container.party
  rescue ActiveRecord::RecordInvalid => e
    @item = e.record
    if turbo_frame_request?
      render :new, status: :unprocessable_entity
    else
      redirect_back_or_to @container.party, alert: @item.errors.full_messages.to_sentence
    end
  end

  def edit
    @item = Current.user.accessible_items.includes(:item_tags, container: :owner).find(params[:id])
    if @item.pack_bound?
      redirect_back_or_to @item.party, alert: "#{@item.entry_label} cannot be edited here"
    elsif @item.trashed?
      redirect_back_or_to @item.party, alert: "Trashed items cannot be edited"
    elsif !@item.manageable_by?(Current.user)
      redirect_back_or_to @item.party, alert: "You can only edit items in your own character's inventory or shared storage.", status: :see_other
    end
  end

  def update
    @item = Current.user.accessible_items.includes(container: :owner).find(params[:id])
    unless @item.manageable_by?(Current.user)
      return redirect_back_or_to @item.party,
                                alert: "You can only edit items in your own character's inventory or shared storage.",
                                status: :see_other
    end

    @item.update_details!(item_params)
    redirect_back_or_to @item.party
  rescue ActiveRecord::RecordInvalid => e
    @item = e.record
    if turbo_frame_request?
      render :edit, status: :unprocessable_entity
    else
      redirect_back_or_to @item.party, alert: @item.errors.full_messages.to_sentence
    end
  end

  def destroy
    @item = Current.user.accessible_items.includes(container: :owner).find(params[:id])
    party = @item.party

    if @item.trashed?
      redirect_back_or_to party, alert: "Trashed items are removed by emptying the trash", status: :see_other
    elsif !@item.manageable_by?(Current.user)
      redirect_back_or_to party, alert: "You can only delete items in your own character's inventory or shared storage.", status: :see_other
    else
      @item.destroy!
      redirect_back_or_to party, status: :see_other
    end
  end

  private
    def item_params
      params.require(:item).permit(
        :name,
        :description,
        :item_category,
        :slot_position,
        :petty,
        :bulky,
        :armor_option,
        :buffer_option,
        :body_modifier_option,
        :agility_modifier_option,
        :control_modifier_option,
        :cyberware_ctl_cost,
        :die_sides,
        :dual_wield,
        :trigger_die_sides,
        :trigger_effect,
        :uses,
        :uses_max,
        cyberware_subtypes: [],
        tag_names: []
      )
    end
end
