# "Bought" and "Never mind", on someone else's wish, plus your shopping
# list of everything you've bought, each moved along as it's ordered, arrives
# and is wrapped. "Bought" can be for you, someone else in the space, or a
# name you type ("Nana", who doesn't use the app): anyone but you, it's
# theirs, not on your shopping or in your total.
class PurchasesController < ApplicationController
  before_action :authenticate_user!
  before_action :set_wish, except: :index

  # GET /shopping
  def index
    purchases = current_user.purchases.includes(wish: [ { user: { avatar_attachment: :blob } }, { purchases: :user } ]).to_a
    # Only people still in your space (they always are, but stay safe).
    purchases.select! { |purchase| purchase.wish.user.space_id == current_space.id }
    @groups = purchases.group_by { |purchase| purchase.wish.user }
                       .sort_by { |person, _| person.display_name.downcase }
    @total_cents = purchases.sum(&:cost_cents)
    # Everyone else's list, one tap away.
    @members = current_space.members_by_name.with_attached_avatar.to_a
    @others = @members.reject { |person| person.id == current_user.id }
    @wish_counts = Wish.listed.where(user_id: @others.map(&:id)).group(:user_id).count
    @open_counts = current_space.open_wish_counts(viewer: current_user)
    # The archive: what you bought that's been given.
    @given = current_user.gifts_given.bought.newest_first.includes(user: { avatar_attachment: :blob })
                         .where(user_id: @others.map(&:id)).to_a
  end

  # POST /wishes/:wish_id/purchase: "Bought". `buyer` is "me" (the
  # default), the id of someone else in your space, or "name" with
  # `buyer_name` typed in ("Nana"). `quantity` is how many they got, added to
  # what they already have down.
  def create
    quantity = params[:quantity].presence&.to_i || 1
    buyer = chosen_buyer or return not_found

    # Counting what's left and saving happen in one transaction. SQLite's
    # transactions here are IMMEDIATE (they take the write lock at BEGIN), so
    # two people buying the last one at once are counted one after the
    # other, and the second is told it's gone rather than both getting it.
    alert = Purchase.transaction do
      status = WishStatus.new(@wish, viewer: current_user) # purchases load inside the lock
      next "Type who bought it." if buyer.user.nil? && buyer.name.nil?
      next "Pick how many." if quantity < 1
      next already_bought_message(status) if quantity > status.remaining

      purchase = purchase_for(buyer)
      purchase.quantity = (purchase.new_record? ? 0 : purchase.quantity) + quantity
      # The new ones haven't been ordered yet, so the gift as a whole hasn't.
      purchase.progress = :in_cart
      purchase.save ? nil : purchase.errors.full_messages.to_sentence
    end

    if alert
      redirect_back_or_to person_path(@wish.user), alert: alert
    else
      redirect_back_or_to person_path(@wish.user), notice: bought_message(buyer, quantity)
    end
  rescue ActiveRecord::RecordNotUnique # a double tap: the first one counted
    redirect_back_or_to person_path(@wish.user), notice: bought_message(buyer, quantity)
  end

  # PATCH /wishes/:wish_id/purchase, from Shopping: how far along your gift
  # is (`progress`: in cart, ordered, arrived, wrapped), or its `tracking`
  # number or link, or what you `paid` for each (blank takes either off). Only your own: one you marked for
  # someone else is theirs to keep track of.
  def update
    purchase = @wish.purchases.find_by(user: current_user) or return not_found

    if params.key?(:tracking)
      purchase.tracking = params[:tracking].to_s
      # Something with a tracking number has been ordered.
      purchase.progress = :ordered if purchase.tracking && purchase.in_cart?
    elsif params.key?(:paid)
      purchase.paid = params[:paid].to_s
    else
      return not_found unless Purchase.progresses.key?(params[:progress].to_s)

      purchase.progress = params[:progress]
    end

    # Not a new look at the wish (see Purchase), and not a change to it.
    if purchase.save(touch: false)
      notice = if params.key?(:tracking) then tracking_message(purchase)
      elsif params.key?(:paid) then paid_message(purchase)
      else progress_message(purchase)
      end
      redirect_back_or_to shopping_path, notice: notice, status: :see_other
    else
      redirect_back_or_to shopping_path, alert: purchase.errors.full_messages.to_sentence, status: :see_other
    end
  end

  # POST /wishes/:wish_id/purchase/give, from Shopping: you gave it. It comes
  # off their list and into both your archives (Gift), with your name on it.
  # The only thing here its owner gets to see.
  def give
    purchase = @wish.purchases.find_by(user: current_user) or return not_found
    person = @wish.user
    Gift.give!(purchase)
    redirect_to shopping_path, notice: "Given! #{@wish.name} is in your archive, and #{person.display_name} can see it's from you.",
                               status: :see_other
  end

  # DELETE /wishes/:wish_id/purchase: "Never mind". With purchase_id, takes
  # back one you marked for someone else (only one you marked).
  def destroy
    purchase = if params[:purchase_id].present?
      @wish.purchases.find_by(id: params[:purchase_id], recorded_by: current_user)
    else
      @wish.purchases.find_by(user: current_user)
    end
    purchase&.destroy
    # A wish its owner took off their list lives only for its buyers.
    @wish.destroy if !@wish.listed? && @wish.purchases.none?
    redirect_back_or_to person_path(@wish.user),
                        notice: "Never mind it is. #{@wish.name} is up for grabs again.", status: :see_other
  end

  private

  Buyer = Data.define(:user, :name) do
    def display_name = user&.display_name || name
  end

  # Who "Bought" is for, or nil (a 404) for someone you can't pick: the
  # wish's owner, or anyone outside your space.
  def chosen_buyer
    case (choice = params[:buyer].to_s)
    when "", "me" then Buyer.new(user: current_user, name: nil)
    when "name" then Buyer.new(user: nil, name: params[:buyer_name].to_s.squish.presence)
    else
      user = current_space.users.where.not(id: @wish.user_id).find_by(id: choice)
      Buyer.new(user:, name: nil) if user
    end
  end

  # What they already have down on this wish, or a new one. A typed name is
  # yours to keep track of: one per name (any case) for everything you mark.
  def purchase_for(buyer)
    purchase = if buyer.user
      @wish.purchases.find_or_initialize_by(user: buyer.user)
    else
      @wish.purchases.where(user_id: nil, recorded_by: current_user)
           .find_by("lower(buyer_name) = ?", buyer.name.downcase) ||
        @wish.purchases.new(buyer_name: buyer.name)
    end
    purchase.recorded_by = current_user if purchase.new_record? && buyer.user != current_user
    purchase
  end

  # Someone else's wish in your space. Your own wish is a 404 here: there is
  # no way to buy from (or learn about purchases on) your own list.
  def set_wish
    @wish = Wish.joins(:user).where(users: { space_id: current_space.id })
                .where.not(user_id: current_user.id).find_by(id: params[:wish_id])
    return not_found unless @wish
    # Buying something its owner took off their list makes no sense, but
    # "Never mind" on one you'd bought, or wrapping it, still works.
    not_found if !@wish.listed? && action_name == "create"
  end

  def bought_message(buyer, quantity)
    what = quantity > 1 ? "#{quantity} of #{@wish.name}" : @wish.name
    if buyer.user == current_user
      "Nice! You're getting #{what}. #{@wish.user.display_name} won't know a thing."
    else
      "Got it: #{buyer.display_name} is getting #{what}. It counts toward #{possessive(buyer.display_name)} shopping, not yours."
    end
  end

  def progress_message(purchase)
    case purchase.progress
    when "ordered" then "Ordered: #{@wish.name}. Keep an eye on the doorstep."
    when "arrived" then "#{@wish.name} arrived. Hide it somewhere good."
    when "wrapped" then "#{@wish.name} is wrapped and ready."
    else "#{@wish.name} is back in your cart."
    end
  end

  def tracking_message(purchase)
    if purchase.tracking
      "Tracking saved for #{@wish.name}."
    else
      "Took the tracking off #{@wish.name}."
    end
  end

  def paid_message(purchase)
    if purchase.paid_cents
      "Saved what you paid for #{@wish.name}. Only you can see it."
    else
      "#{@wish.name} is back to its list price in your totals."
    end
  end

  def already_bought_message(status)
    return "Someone beat you to it: #{@wish.name} is all bought." if status.remaining.zero?

    "Only #{status.remaining} left to buy for #{@wish.name}."
  end

  def possessive(name) = helpers.possessive(name)
end
