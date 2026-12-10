# Someone else's list, with what's been bought from it. Only people in your
# own space; anyone else is a 404. Your own "list" is WishesController,
# which never shows purchases.
class PeopleController < ApplicationController
  before_action :authenticate_user!

  def show
    @person = current_space.users.find_by(id: params[:id]) or return not_found
    return redirect_to(wishes_path) if @person == current_user

    wishes = @person.listed_wishes.includes(purchases: :user).to_a
    statuses = wishes.map { |wish| WishStatus.new(wish, viewer: current_user) }
    @open, @bought = statuses.partition { |status| !status.all_bought? }
    # Who you can mark a gift as bought by ("Nana bought this").
    @members = current_space.members_by_name.to_a
  end
end
