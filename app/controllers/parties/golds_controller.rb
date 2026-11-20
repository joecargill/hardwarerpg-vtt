class Parties::GoldsController < ApplicationController
  def update
    @party = Party.find(params[:party_id])

    if params[:delta].present?
      @party.adjust_gold!(params[:delta])
    else
      @party.set_gold!(params[:gold])
    end

    redirect_to @party
  end
end
