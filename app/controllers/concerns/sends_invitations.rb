# Making and re-sending invitation links, for organizers (their own space,
# SpaceInvitationsController) and admins (any space, Admin::InvitationsController).
#
# The join link holds the raw token, which is only known at the moment it's
# made, so it's handed to the next page once through the flash for copying.
module SendsInvitations
  extend ActiveSupport::Concern

  private

  # Saves the invitation and emails it where it can. Returns whether it saved.
  def issue_invitation(invitation)
    return false unless invitation.save

    deliver_invitation(invitation, invitation.raw_token)
    true
  end

  # A fresh link for a pending invitation; the old one stops working.
  def reissue_invitation(invitation)
    deliver_invitation(invitation, invitation.rotate_token!, resent: true)
  end

  def deliver_invitation(invitation, raw_token, resent: false)
    join_url = join_link(raw_token)
    emailed = invitation.email.present? && AppSettings.smtp_configured?
    InvitationMailer.invite(invitation, join_url).deliver_later if emailed
    flash[:invite_link] = join_url
    flash[:notice] =
      if resent
        emailed ? "New link emailed to #{invitation.email}; the old one no longer works." : "New link made; the old one no longer works."
      else
        emailed ? "Invitation emailed to #{invitation.email}." : "Invitation made. Copy the link below and send it however you like."
      end
  end

  # APP_URL (or the URL saved at setup) rather than the request's Host
  # header, which a client controls.
  def join_link(raw_token)
    invitation_url(raw_token, **AppSettings.url_options)
  end
end
