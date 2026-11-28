module Admin
  # Everyone with an account, in every space: make or unmake admins and
  # organizers, help someone who lost their phone back in, or delete an
  # account (and its list).
  class UsersController < BaseController
    before_action :set_user, except: :index
    before_action :protect_self, only: [ :update, :destroy ]

    def index
      @users = User.includes(:space).order(:display_name)
      @passkey_counts = Passkey.group(:user_id).count
    end

    def update
      # One role at a time, named explicitly: admin (the whole server) or
      # organizer (invites into their own space).
      role_params = params.require(:user)
      role = role_params.key?(:admin) ? :admin : :organizer
      @user.update!(role => role_params[role] == "1")
      now = @user.public_send(:"#{role}?")
      role = role == :admin ? "an admin" : "an organizer of #{@user.space.name}"
      redirect_back_or_to admin_users_path, notice: "#{@user.display_name} is #{now ? 'now' : 'no longer'} #{role}."
    end

    def reset_security
      @user.reset_sign_in_security!
      message = "Removed #{@user.display_name}'s passkeys and two-step verification."
      message += @user.password_set? ? " They can sign in with their password, or reset it from the sign-in page." : " They'll need to reset their password from the sign-in page."
      redirect_to admin_users_path, notice: message
    end

    # Shows a one-time password reset link to pass on by hand.
    def password_link
      @reset_url = edit_user_password_url(reset_password_token: @user.generate_password_reset_token!, **AppSettings.url_options)
    end

    def destroy
      @user.destroy
      redirect_to admin_users_path, notice: "#{@user.display_name}'s account and list were deleted.", status: :see_other
    end

    private

    def set_user
      @user = User.find(params[:id])
    end

    def protect_self
      redirect_to admin_users_path, alert: "You can't change or delete your own account here." if @user == current_user
    end
  end
end
