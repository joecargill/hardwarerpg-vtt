class PartyInvitesController < ApplicationController
  allow_unauthenticated_access only: :show
  before_action :resume_session, only: :show

  def show
    @invite = PartyInvite.active.includes(:party).find_by(token: params[:token])
    return if @invite.nil?

    if authenticated?
      @existing_membership = @invite.party.membership_for(Current.user)
    else
      session[:return_to_after_authenticating] = invite_path(@invite.token)
    end
  end
end
