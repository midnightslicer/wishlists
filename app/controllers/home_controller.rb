# The space's front page: everyone's list as a card. Yours says how many
# wishes are on it; everyone else's also says how many are still up for
# grabs, which you'd never see about your own.
class HomeController < ApplicationController
  before_action :authenticate_user!

  def show
    @members = current_space.members_by_name.with_attached_avatar.to_a
    @others = @members.reject { |member| member == current_user }
    listed = Wish.listed.where(user_id: @members.map(&:id))
    @wish_counts = listed.group(:user_id).count
    # Only for other people's lists: wishes with some left to buy.
    @open_counts = current_space.open_wish_counts(viewer: current_user)
    @my_purchases = current_user.purchases.count
  end
end
