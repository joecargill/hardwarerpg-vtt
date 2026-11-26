class PartyInvites::AcceptancesController < ApplicationController
  def create
    if Current.user.demo?
      return redirect_to(root_path, alert: "Demo accounts cannot join other parties.", status: :see_other)
    end

    @invite = PartyInvite.active.includes(:party).find_by(token: params[:invite_token])
    if @invite.nil?
      redirect_to root_path, alert: "This invite link is invalid or has been revoked."
      return
    end

    already_member = @invite.party.member?(Current.user)
    @invite.accept!(Current.user)
    notice = already_member ? "You're already in #{@invite.party.name}." : "You joined #{@invite.party.name}!"
    redirect_to @invite.party, notice: notice
  rescue ActiveRecord::RecordInvalid
    redirect_to root_path, alert: "This invite link is invalid or has been revoked."
  end
end
