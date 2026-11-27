class Characters::ConditionsController < ApplicationController
  before_action :set_character
  before_action :require_character_manager, except: :show

  def new
    @kind = Item::Conditionable::CONDITION_KINDS.include?(params[:kind].to_s) ? params[:kind].to_s : "wound"
    @condition = @character.pack.items.build(
      party: @character.party,
      condition_kind: @kind,
      condition_value: 1,
      condition_source: @kind == "strain" ? "stress" : "gunshot"
    )
  end

  def show
    @condition = @character.pack.items.active.conditions.includes(container: :owner).find(params[:id])
  end

  def create
    kind = params[:kind].presence || params.dig(:item, :condition_kind)
    value = (params[:condition_value].presence || params.dig(:item, :condition_value) || 1).to_i
    source = params[:condition_source].presence || params.dig(:item, :condition_source)

    @character.add_condition!(kind, value: value, source: source)
    respond_to_condition_change
  rescue ArgumentError, ActiveRecord::RecordInvalid => e
    if turbo_frame_request? && e.respond_to?(:record) && e.record
      @condition = e.record
      @kind = @condition.condition_kind || "wound"
      render :new, status: :unprocessable_entity
    else
      message = e.respond_to?(:record) && e.record ? e.record.errors.full_messages.to_sentence : e.message
      redirect_back_or_to @character, alert: message
    end
  end

  def update
    @condition = if params.key?(:delta)
      @character.adjust_condition!(params[:id], delta: params[:delta])
    else
      value = params.dig(:item, :condition_value) || params[:condition_value]
      source = params.dig(:item, :condition_source) || params[:condition_source]
      @character.update_condition!(params[:id], value: value, source: source)
    end

    if turbo_frame_request?
      render :show
    else
      respond_to_condition_change
    end
  rescue ActiveRecord::RecordInvalid => e
    redirect_back_or_to @character, alert: e.record.errors.full_messages.to_sentence
  end

  def destroy
    @character.remove_condition!(params[:id])
    respond_to_condition_change(html_status: :see_other)
  end

  private
    def set_character
      @character = Current.user.accessible_characters.find(params[:character_id])
    end

    def require_character_manager
      return if @character.manageable_by?(Current.user)

      redirect_back_or_to @character, alert: "You can only modify your own character.", status: :see_other
    end

    def respond_to_condition_change(html_status: :found)
      respond_to do |format|
        format.turbo_stream do
          @character = Character.includes(
            :user,
            party: :party_memberships,
            pack: { items: :item_tags },
            installed_cyberware: { items: :item_tags }
          ).find(@character.id)
          @membership = @character.party.membership_for(Current.user)
          @on_character_sheet = character_sheet_request?
          @trashed_count = @character.party.items.trashed.count if @on_character_sheet
          render "characters/conditions/character_card"
        end
        format.html { redirect_back_or_to @character, status: html_status }
      end
    end

    def character_sheet_request?
      return false if request.referer.blank?

      URI.parse(request.referer).path == character_path(@character)
    rescue URI::InvalidURIError
      false
    end
end
