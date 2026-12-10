# Invitation links: Hearth Auth handles the join form and its passkey or
# password (HearthAuth::InvitationsController). Here: the new account goes
# into the invitation's space. Everyone belongs to exactly one space, so
# someone already signed in is asked to sign out first rather than switching.
class InvitationsController < HearthAuth::InvitationsController
  private

  def find_invitation(raw_token)
    Invitation.includes(:space, :invited_by).find_by_raw_token(raw_token)
  end

  def new_signup_user(attributes = {})
    User.new({ color: User.suggested_color(@invitation.space) }.merge(attributes))
  end

  def prepare_invited_user(user)
    user.space = @invitation.space
    user.organizer = @invitation.organizer
  end

  def accept_signed_in? = false

  def after_join_path(_user) = wishes_path
end
