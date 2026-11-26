class ProfilesController < ApplicationController
  def edit
    @user = Current.user
  end

  def update
    @user = Current.user
    if @user.demo?
      return redirect_to(edit_profile_path, alert: "Profile settings cannot be changed on the demo account.", status: :see_other)
    end

    if @user.update(profile_params)
      redirect_to edit_profile_path, notice: "Settings saved."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def profile_params
      params.require(:user).permit(:name, :theme)
    end
end
