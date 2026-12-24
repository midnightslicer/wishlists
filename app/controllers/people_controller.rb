# Someone else's list, with what's been bought from it. Only people in your
# own space; anyone else is a 404. Your own "list" is WishesController,
# which never shows purchases.
class PeopleController < ApplicationController
  before_action :authenticate_user!

  def show
    return redirect_to(wishes_path) if params[:id] == current_user.to_param

    # Who you can mark a gift as bought by ("Nana bought this"), and who
    # bought what.
    @members = current_space.people
    @person = @members.find { |member| member.to_param == params[:id] } or return not_found

    wishes = @person.listed_wishes.includes(:purchases).to_a
    current_space.introduce(wishes.flat_map(&:purchases), :user, :recorded_by)
    statuses = wishes.map { |wish| WishStatus.new(wish, viewer: current_user) }
    @open, @bought = statuses.partition { |status| !status.all_bought? }
  end
end
