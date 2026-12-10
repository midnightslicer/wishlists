# A single-use, expiring link into a space (HearthAuth::Invitable: token
# digest, expiry, accept!). Only a digest of the link's token is stored.
class Invitation < ApplicationRecord
  include HearthAuth::Invitable
  invitation_group :space

  # Everyone belongs to one space, so an address with an account already
  # can't be invited anywhere.
  validate :email_not_taken, on: :create

  private

  def email_not_taken
    errors.add(:email, "already has an account here") if existing_user
  end
end
