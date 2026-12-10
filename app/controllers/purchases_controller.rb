# "I bought this" and "Never mind", on someone else's wish, plus your
# shopping list of everything you've bought. You can also mark a gift as
# bought by someone else in the space ("Nana bought this", for someone who
# doesn't use the app): it's theirs, on their shopping, not yours.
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
    @total_cents = purchases.sum { |purchase| purchase.wish.price_cents * purchase.quantity }
    # What you marked as other people's, by buyer: kept apart from your own
    # total. recorded_by can't own the wish (Purchase), so never yours.
    recorded = current_user.purchases_recorded.where.not(user_id: current_user.id)
                           .includes(:user, wish: [ { user: { avatar_attachment: :blob } }, { purchases: :user } ]).to_a
    recorded.select! { |purchase| purchase.wish.user.space_id == current_space.id && purchase.user.space_id == current_space.id }
    @recorded_groups = recorded.group_by(&:user).sort_by { |person, _| person.display_name.downcase }
    # Everyone else's list, one tap away.
    @members = current_space.members_by_name.with_attached_avatar.to_a
    @others = @members.reject { |person| person.id == current_user.id }
    @wish_counts = Wish.listed.where(user_id: @others.map(&:id)).group(:user_id).count
    @open_counts = current_space.open_wish_counts(viewer: current_user)
  end

  # POST /wishes/:wish_id/purchase: buy (or change how many you bought).
  def create
    quantity = params[:quantity].presence&.to_i || 1
    return create_for_someone_else(quantity) if params[:buyer_id].present? && params[:buyer_id].to_s != current_user.id.to_s

    # Counting what's left and saving happen in one transaction. SQLite's
    # transactions here are IMMEDIATE (they take the write lock at BEGIN), so
    # two people buying the last one at once are counted one after the
    # other, and the second is told it's gone rather than both getting it.
    alert = Purchase.transaction do
      status = WishStatus.new(@wish, viewer: current_user) # purchases load inside the lock
      next already_bought_message(status) if quantity > status.max_for_viewer

      purchase = status.mine || @wish.purchases.new(user: current_user)
      purchase.quantity = quantity
      purchase.save ? nil : purchase.errors.full_messages.to_sentence
    end

    if alert
      redirect_back_or_to person_path(@wish.user), alert: alert
    else
      redirect_back_or_to person_path(@wish.user), notice: bought_message(quantity)
    end
  rescue ActiveRecord::RecordNotUnique # a double tap: the first one counted
    redirect_back_or_to person_path(@wish.user), notice: bought_message(quantity)
  end

  # DELETE /wishes/:wish_id/purchase: "Never mind". With buyer_id, takes
  # back one you marked for someone else (only one you marked).
  def destroy
    purchase = if params[:buyer_id].present?
      @wish.purchases.find_by(user_id: params[:buyer_id], recorded_by: current_user)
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

  # "Nana bought this": adds `quantity` to what the buyer has down for this
  # wish. The buyer is anyone else in your space but the wish's owner.
  def create_for_someone_else(quantity)
    buyer = current_space.users.where.not(id: [ current_user.id, @wish.user_id ]).find_by(id: params[:buyer_id])
    return not_found unless buyer

    alert = Purchase.transaction do
      status = WishStatus.new(@wish, viewer: current_user)
      next "Pick how many #{buyer.display_name} got." if quantity < 1
      next already_bought_message(status, left: status.remaining) if quantity > status.remaining

      purchase = @wish.purchases.find_or_initialize_by(user: buyer)
      purchase.recorded_by ||= current_user if purchase.new_record?
      purchase.quantity = purchase.new_record? ? quantity : purchase.quantity + quantity
      purchase.save ? nil : purchase.errors.full_messages.to_sentence
    end

    if alert
      redirect_back_or_to person_path(@wish.user), alert: alert
    else
      what = quantity > 1 ? "#{quantity} of #{@wish.name}" : @wish.name
      redirect_back_or_to person_path(@wish.user),
                          notice: "Got it: #{buyer.display_name} is getting #{what}. It counts toward #{possessive(buyer.display_name)} shopping, not yours."
    end
  rescue ActiveRecord::RecordNotUnique
    redirect_back_or_to person_path(@wish.user), alert: "That didn't save. Try again?"
  end

  # Someone else's wish in your space. Your own wish is a 404 here: there is
  # no way to buy from (or learn about purchases on) your own list.
  def set_wish
    @wish = Wish.joins(:user).where(users: { space_id: current_space.id })
                .where.not(user_id: current_user.id).find_by(id: params[:wish_id])
    return not_found unless @wish
    # Buying something its owner took off their list makes no sense, but
    # "Never mind" on one you'd bought still works.
    not_found if !@wish.listed? && action_name != "destroy"
  end

  def bought_message(quantity)
    name = @wish.user.display_name
    quantity > 1 ? "Nice! You're getting #{quantity} of #{@wish.name}. #{name} won't know a thing." :
                   "Nice! You're getting #{@wish.name}. #{name} won't know a thing."
  end

  def already_bought_message(status, left: status.max_for_viewer)
    return "Someone beat you to it: #{@wish.name} is all bought." if left.zero?

    "Only #{left} left to buy for #{@wish.name}."
  end

  def possessive(name) = helpers.possessive(name)
end
