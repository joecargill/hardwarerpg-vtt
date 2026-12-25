class Parties::GoldsController < ApplicationController
  include PartyAuthorization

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
end
