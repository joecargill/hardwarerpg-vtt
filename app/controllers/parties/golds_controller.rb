class Parties::GoldsController < ApplicationController
  include PartyAuthorization

  before_action :set_party

  def edit
  end

  def update
    @party.update_gold!(
      gold: params[:gold],
      delta: params[:delta],
      amount: params[:amount],
      operation: params[:operation]
    )

    redirect_to @party
  end
end
