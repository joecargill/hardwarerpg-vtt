class Characters::RecoveriesController < ApplicationController
  before_action :set_character
  before_action :require_character_manager

  def new
  end

  def create
    @recovery_result = perform_recovery

    if turbo_frame_request?
      if @recovery_result.improvement_results.any? || @recovery_result.superficial_only_completions.any?
        render :summary
      else
        render html: helpers.turbo_frame_tag("item_editor_frame")
      end
    else
      redirect_to @character, notice: recovery_summary_notice(@recovery_result), status: :see_other
    end
  rescue ArgumentError, ActiveRecord::RecordInvalid => e
    message = e.respond_to?(:record) && e.record ? e.record.errors.full_messages.to_sentence : e.message
    if turbo_frame_request?
      @character.reload
      flash.now[:alert] = message
      render :new, status: :unprocessable_entity
    else
      redirect_back_or_to @character, alert: message
    end
  end

  private
    def set_character
      @character = Current.user.accessible_characters
                          .includes(pack: :items, installed_cyberware: :items)
                          .find(params[:character_id])
    end

    def require_character_manager
      return if @character.manageable_by?(Current.user)

      redirect_back_or_to @character, alert: "You can only modify your own character.", status: :see_other
    end

    def perform_recovery
      case params[:mode].to_s
      when "short_rest"
        @character.short_rest!
      when "nights_rest"
        @character.nights_rest!
      else
        duration = Integer(params[:duration].presence || "1", 10)
        unit = params[:unit].to_s == "weeks" ? "weeks" : "days"
        days = unit == "weeks" ? duration * Item::Conditionable::RECOVERY_POINTS_PER_WEEK : duration
        treatment = params[:treatment].presence || "home"
        restore_attributes = ActiveModel::Type::Boolean.new.cast(params[:restore_attributes]) == true

        @character.recover!(
          days: days,
          treatment: treatment,
          restore_attributes: restore_attributes
        )
      end
    end

    def recovery_summary_notice(result)
      parts = []
      if result.recovered_wounds.any?
        parts << "recovered #{result.recovered_wounds.size} #{'Wound'.pluralize(result.recovered_wounds.size)}"
      end
      if result.recovered_strains.any?
        parts << "recovered #{result.recovered_strains.size} #{'Strain'.pluralize(result.recovered_strains.size)}"
      end
      parts << "cleared #{result.fatigue_cleared} Fatigue" if result.fatigue_cleared.positive?
      parts << "restored Stamina" if result.stamina_restored
      parts << "restored Attributes" if result.attributes_restored
      parts << "spent #{result.creds_spent} creds" if result.creds_spent.positive?

      base_notice = parts.empty? ? "Rested — no changes needed." : "#{parts.to_sentence.upcase_first}."
      if result.deprived
        base_notice = "#{base_notice} Deprived: Stamina, Attributes and Fatigue cannot be recovered."
      end
      return base_notice if result.improvement_results.empty?

      "#{base_notice} #{result.improvement_results.map(&:message).join(' ')}"
    end
end
