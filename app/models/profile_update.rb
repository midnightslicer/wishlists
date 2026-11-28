# Saves the profile form on the account page: name, color, photo and
# birthday.
class ProfileUpdate
  PERMITTED = [ :display_name, :color, :custom_color, :avatar, :remove_avatar, :birthday ].freeze

  attr_reader :user

  def initialize(user, params:)
    @user = user
    @params = params
  end

  def save
    user.update(@params.require(:user).permit(*PERMITTED))
  end
end
