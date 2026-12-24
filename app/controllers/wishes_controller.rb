# Your own list: add, change and take things off. Nothing here ever looks
# at purchases, so your list can't give away what's been bought.
class WishesController < ApplicationController
  before_action :authenticate_user!
  before_action :set_wish, only: [ :edit, :update, :destroy ]

  def index
    @wish = current_user.wishes.new
    load_list
  end

  def new
    @wish = current_user.wishes.new
  end

  # PATCH /wishes/order: My list after a drag (or arrow keys on the handle).
  def reorder
    Wish.transaction { Wish.arrange(current_user, params.require(:ids)) }
    head :no_content
  end

  def create
    @wish = current_user.wishes.new(wish_params)
    if @wish.save
      redirect_to wishes_path, notice: "Added #{@wish.name} to your list."
    else
      load_list
      render :index, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @wish.update(wish_params)
      redirect_to wishes_path, notice: "Saved."
    else
      render :edit, status: :unprocessable_content
    end
  end

  # Same words whether or not anyone had bought it (see Wish#take_off_list!).
  def destroy
    @wish.take_off_list!
    redirect_to wishes_path, notice: "Took #{@wish.name} off your list.", status: :see_other
  end

  private

  # Gifts are what's been given (or what you said you got), never what's
  # only been bought: the archive on your list is safe to show you.
  def load_list
    @wishes = current_user.listed_wishes.to_a
    @received = current_user.gifts_received.newest_first.to_a
    current_space.introduce(@received, :giver)
    @members = current_space.people.reject { |person| person == current_user }
  end

  def set_wish
    @wish = current_user.listed_wishes.find_by(id: params[:id]) or not_found
  end

  def wish_params
    params.require(:wish).permit(:name, :price, :link, :quantity)
  end
end
