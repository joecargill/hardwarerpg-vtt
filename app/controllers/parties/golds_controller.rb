class Parties::GoldsController < ApplicationController
  before_action :set_party

  def edit
  end

  def update
    if params[:delta].present?
      @party.adjust_gold!(params[:delta])
    else
      @party.set_gold!(params[:gold])
    end

    redirect_to @party
  end

  private
    def set_party
      @party = Current.user.parties.find(params[:party_id])
    end
end
