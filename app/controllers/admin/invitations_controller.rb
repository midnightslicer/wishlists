module Admin
  # Invitations into any space. Organizers invite into their own space from
  # the space page (SpaceInvitationsController).
  class InvitationsController < BaseController
    include HearthAuth::SendsInvitations

    def index
      @invitations = Invitation.includes(:space, :invited_by).order(created_at: :desc)
    end

    def new
      space = Space.find_by(id: params[:space_id]) || current_space
      @invitation = Invitation.new(space: space, organizer: params[:organizer].present?)
      @spaces = Space.order(:name)
    end

    def create
      @invitation = Invitation.new(invitation_params.merge(invited_by: current_user))
      if issue_invitation(@invitation)
        redirect_to admin_invitation_path(@invitation)
      else
        @spaces = Space.order(:name)
        render :new, status: :unprocessable_content
      end
    end

    def show
      @invitation = Invitation.includes(:space).find(params[:id])
      @join_url = flash[:invite_link]
    end

    def resend
      invitation = Invitation.find(params[:id])
      if invitation.pending?
        reissue_invitation(invitation)
        redirect_to admin_invitation_path(invitation)
      else
        redirect_to admin_invitations_path, alert: "That invitation can no longer be used."
      end
    end

    def destroy
      Invitation.find(params[:id]).destroy
      redirect_to admin_invitations_path, notice: "Invitation cancelled.", status: :see_other
    end

    private

    def invitation_params
      params.require(:invitation).permit(:email, :space_id, :note, :organizer)
    end
  end
end
