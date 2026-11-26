class DemoSessionsController < ApplicationController
  allow_unauthenticated_access only: :create
  rate_limit to: 20, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Try again later." }

  def create
    unless DemoSandbox.enabled?
      return redirect_to(new_session_path, alert: "Demo mode is currently disabled.", status: :see_other)
    end

    player, party = DemoSandbox.ensure_ready!
    session.delete(:return_to_after_authenticating)
    start_new_session_for(player)
    redirect_to party_path(party)
  end
end
