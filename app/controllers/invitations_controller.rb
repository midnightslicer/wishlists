# Public invitation flow. The link's token is the only credential: the
# person creates an account (passkey or password) and lands in the space
# the invitation is for. Everyone belongs to exactly one space, so someone
# already signed in is asked to sign out first rather than switching.
class InvitationsController < ApplicationController
  include AccountSignup

  before_action :set_invitation
  before_action :require_signed_out, except: :show
  rate_limit to: 10, within: 1.minute, only: [ :join, :passkey_options ], with: -> {
    redirect_to invitation_path(params[:token]), alert: "Too many attempts. Wait a minute and try again."
  }

  # GET /invitations/:token
  def show
    return render(:signed_in) if current_user

    @user = User.new(email: @invitation.email, color: User.suggested_color(@invitation.space))
  end

  # POST /invitations/:token/passkey_options
  def passkey_options
    render_signup_passkey_options(build_user)
  end

  # POST /invitations/:token/join
  def join
    @user = build_user
    if attach_signup_passkey(@user) && create_member
      sign_in(:user, @user)
      redirect_to wishes_path, notice: "Welcome to #{@invitation.space.name}! Start your list here."
    else
      render :show, status: :unprocessable_content
    end
  end

  private

  def set_invitation
    @invitation = Invitation.includes(:space, :invited_by).find_by_raw_token(params[:token])
    render :invalid, status: :not_found, formats: :html unless @invitation&.pending?
  end

  def require_signed_out
    redirect_to invitation_path(params[:token]) if current_user
  end

  def build_user
    user = User.new(signup_params)
    user.email = @invitation.email if @invitation.email.present?
    user.space = @invitation.space
    user.organizer = @invitation.organizer
    user
  end

  def create_member
    created = false
    User.transaction do
      # Claim the invitation first: the conditional update makes it single use
      # even if the form is submitted twice at once.
      raise ActiveRecord::Rollback unless @invitation.accept!
      raise ActiveRecord::Rollback unless @user.save

      created = true
    end
    @user.errors.add(:base, "This invitation has already been used.") unless created || @user.errors.any?
    created
  end
end
