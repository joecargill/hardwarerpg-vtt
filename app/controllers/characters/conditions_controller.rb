class Characters::ConditionsController < ApplicationController
  before_action :set_character

  def create
    @character.add_condition!(params[:kind])
    redirect_back_or_to @character
  rescue ArgumentError, ActiveRecord::RecordInvalid => e
    message = e.respond_to?(:record) && e.record ? e.record.errors.full_messages.to_sentence : e.message
    redirect_back_or_to @character, alert: message
  end

  def update
    value = params.dig(:item, :condition_value) || params[:condition_value]
    @character.update_condition!(params[:id], value: value)
    redirect_back_or_to @character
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
end
