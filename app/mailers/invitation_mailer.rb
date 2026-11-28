class InvitationMailer < ApplicationMailer
  def invite(invitation, join_url)
    @invitation = invitation
    @join_url = join_url
    @space = invitation.space
    @inviter = invitation.invited_by
    @note = invitation.note

    mail(to: invitation.email, subject: "Join #{@space.name} on #{@app_name}")
  end
end
