# Organizers (and admins) inviting people into their own space: the invite
# form, with who's still to join under it. Organizers get here from the
# "Invite someone" button on Everyone; admins can also invite into any space
# from Admin > Invitations.
class SpaceInvitationsController < ApplicationController
  include HearthAuth::SendsInvitations

  before_action :authenticate_user!
  before_action -> { not_found unless current_user.can_invite? }
  before_action :set_invitation, only: [ :show, :resend, :destroy ]
  # An address that already has an account can't be invited ("already has an
  # account here"), which says that it has one, even in another family's
  # space. That can't be hidden while one email is one account, so it's kept
  # slow: plenty for inviting a family, useless for trying a list of addresses.
  rate_limit to: 20, within: 1.hour, only: :create, by: -> { "space-invite:#{current_user.id}" }, with: -> {
    redirect_to new_space_invitation_path, alert: "That's a lot of invitations at once. Wait a while and try again."
  }

  def new
    @invitation = current_space.invitations.new
    load_pending
  end

  def create
    @invitation = current_space.invitations.new(invitation_params.merge(invited_by: current_user))
    if issue_invitation(@invitation)
      redirect_to space_invitation_path(@invitation)
    else
      load_pending
      render :new, status: :unprocessable_content
    end
  end

  def show
    @join_url = flash[:invite_link]
  end

  def resend
    if @invitation.pending?
      reissue_invitation(@invitation)
      redirect_to space_invitation_path(@invitation)
    else
      redirect_to new_space_invitation_path, alert: "That invitation can no longer be used."
    end
  end

  def destroy
    @invitation.destroy
    redirect_to new_space_invitation_path, notice: "Invitation cancelled. That link won't work now.", status: :see_other
  end

  private

  def load_pending
    @pending = current_space.invitations.includes(:invited_by).order(created_at: :desc).select(&:pending?)
  end

  def set_invitation
    @invitation = current_space.invitations.find_by(id: params[:id]) or not_found
  end

  def invitation_params
    params.require(:invitation).permit(:email, :note, :organizer)
  end
end
