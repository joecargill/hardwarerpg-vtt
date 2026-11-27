class ItemsController < ApplicationController
  def show
    @item = Current.user.accessible_items.includes(:item_tags, container: :owner).find(params[:id])
    if @item.condition?
      redirect_back_or_to @item.party, alert: "#{@item.condition_label} cannot be viewed here"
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

    @container.add_item!(**create_item_attributes)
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
    if @item.condition?
      redirect_back_or_to @item.party, alert: "#{@item.condition_label} cannot be edited here"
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

    @item.update_details!(**update_item_attributes)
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
    def create_item_attributes
      attrs = {
        name: item_params[:name],
        slot_position: item_params[:slot_position],
        petty: item_params[:petty],
        bulky: item_params[:bulky]
      }
      assign_optional_trait_attributes(attrs)
    end

    def update_item_attributes
      attrs = { name: item_params[:name] }
      attrs[:petty] = item_params[:petty] if item_params.key?(:petty)
      attrs[:bulky] = item_params[:bulky] if item_params.key?(:bulky)
      assign_optional_trait_attributes(attrs)
    end

    def assign_optional_trait_attributes(attrs)
      attrs[:description] = item_params[:description] if item_params.key?(:description)
      attrs[:item_category] = item_params[:item_category] if item_params.key?(:item_category)
      attrs[:cyberware_subtypes] = item_params[:cyberware_subtypes] if item_params.key?(:cyberware_subtypes)
      attrs[:protection_type] = item_params[:protection_type] if item_params.key?(:protection_type)
      attrs[:protection_option] = item_params[:protection_option] if item_params.key?(:protection_option)
      attrs[:die_sides] = item_params[:die_sides] if item_params.key?(:die_sides)
      attrs[:dual_wield] = item_params[:dual_wield] if item_params.key?(:dual_wield)
      attrs[:trigger_die_sides] = item_params[:trigger_die_sides] if item_params.key?(:trigger_die_sides)
      attrs[:trigger_effect] = item_params[:trigger_effect] if item_params.key?(:trigger_effect)
      attrs[:uses] = item_params[:uses] if item_params.key?(:uses)
      attrs[:uses_max] = item_params[:uses_max] if item_params.key?(:uses_max)
      attrs[:tag_names] = item_params[:tag_names] if item_params.key?(:tag_names)
      attrs
    end

    def item_params
      params.require(:item).permit(
        :name,
        :description,
        :item_category,
        :slot_position,
        :petty,
        :bulky,
        :protection_type,
        :protection_option,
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
