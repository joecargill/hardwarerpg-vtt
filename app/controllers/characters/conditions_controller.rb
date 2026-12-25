class Characters::ConditionsController < ApplicationController
  MODAL_KINDS = %w[ fatigue wound strain ].freeze

  before_action :set_character
  before_action :require_character_manager, except: :show

  def new
    @kind = MODAL_KINDS.include?(params[:kind].to_s) ? params[:kind].to_s : "fatigue"
    preview_kind = @kind == "strain" ? "strain" : "wound"
    @condition = @character.pack.items.build(
      party: @character.party,
      condition_kind: preview_kind,
      condition_value: 1,
      condition_source: preview_kind == "strain" ? "stress" : "gunshot"
    )
  end

  def show
    @condition = @character.pack.items.active.conditions.includes(container: :owner).find(params[:id])
  end

  def create
    kind = params[:kind].presence || params.dig(:item, :condition_kind)
    if kind.to_s == "fatigue"
      @character.add_fatigue!
    else
      value = (params[:condition_value].presence || params.dig(:item, :condition_value) || 1).to_i
      source = params[:condition_source].presence || params.dig(:item, :condition_source)
      @character.add_condition!(kind, value: value, source: source)
    end
    redirect_back_or_to @character
  rescue ArgumentError, ActiveRecord::RecordInvalid => e
    if turbo_frame_request? && e.respond_to?(:record) && e.record
      @condition = e.record
      @kind = kind.to_s == "fatigue" ? "fatigue" : (@condition.condition_kind || "wound")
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
      redirect_back_or_to @character
    end
  rescue ActiveRecord::RecordInvalid => e
    redirect_back_or_to @character, alert: e.record.errors.full_messages.to_sentence
  end

  def destroy
    @character.remove_condition!(params[:id])
    redirect_back_or_to @character, status: :see_other
  end

  private
    def set_character
      @character = Current.user.accessible_characters.find(params[:character_id])
    end

    def require_character_manager
      return if @character.manageable_by?(Current.user)

      redirect_back_or_to @character, alert: "You can only modify your own character.", status: :see_other
    end
end
