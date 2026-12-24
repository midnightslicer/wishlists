# The space's front page: everyone's list as a card. Yours says how many
# wishes are on it; everyone else's also says how many are still up for
# grabs, which you'd never see about your own.
class HomeController < ApplicationController
  before_action :authenticate_user!

  def show
    @others = current_space.people.reject { |member| member == current_user }
    # Counted apart from the others, whose counts look at purchases.
    @my_wishes = current_user.listed_wishes.count
    # Only for other people's lists: with how many are left to buy.
    @list_counts = current_space.list_counts(viewer: current_user)
    @my_purchases = current_user.purchases.count
  end
end
