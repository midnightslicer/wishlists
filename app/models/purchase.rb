# "Bought": someone in the wish owner's space has bought (some of)
# it. Shown to everyone in the space but the owner, so nobody buys the same
# gift twice and the owner still gets a surprise.
#
# Who bought it is either `user` (someone with an account: it's on their
# shopping and in their total) or just `buyer_name`, typed in for someone
# without one ("Nana"). Usually it's whoever tapped "Bought", but anyone can
# mark a gift for someone else; then `recorded_by` is who marked it, it
# stays out of their own total, and they can take it back.
#
# `progress` is how far along the gift is (in cart, ordered, arrived,
# wrapped), for the buyer's own keeping track on Shopping. Like everything
# about a purchase, the wish's owner never sees it. So is `tracking`, a
# number or link to follow its delivery (see Tracking).
class Purchase < ApplicationRecord
  belongs_to :wish
  belongs_to :user, optional: true
  belongs_to :recorded_by, class_name: "User", optional: true

  # In order: each step is the next thing that happens to a gift.
  enum :progress, { in_cart: 0, ordered: 1, arrived: 2, wrapped: 3 }, validate: true

  normalizes :buyer_name, with: ->(name) { name.squish.presence }
  normalizes :tracking, with: ->(text) { Tracking.normalize(text) }

  validates :quantity, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: Wish::MAX_QUANTITY }
  validates :wish_id, uniqueness: { scope: :user_id }, if: :user_id
  validates :buyer_name, length: { maximum: 60 }
  validate :one_buyer
  validate :not_your_own_wish
  validate :same_space
  validate :recorder_fits
  validate :tracking_works

  # Buying (or changing how many) is when you last looked at the wish.
  # Moving it along (ordered, wrapped) isn't: that keeps "changed since".
  before_save :remember_wish, if: -> { new_record? || quantity_changed? }

  Change = Data.define(:field, :was, :now)

  # The wish changed (name, price, link or how many) after this was bought.
  def wish_changed_since?
    return wish_changes.any? if seen_details?

    wish.changed_at.present? && wish.changed_at > updated_at
  end

  # What's different from when you bought it, as [Change]. Empty when it
  # was changed back, or when it was bought before details were kept.
  def wish_changes
    return [] unless seen_details?

    { name: seen_name, price_cents: seen_price_cents, link: seen_link, quantity: seen_quantity }
      .filter_map { |field, was| Change.new(field:, was:, now: wish[field]) if wish[field] != was }
  end

  def seen_details?
    !seen_name.nil?
  end

  # Marked by someone other than the buyer.
  def recorded_for_someone?
    recorded_by_id.present? && recorded_by_id != user_id
  end

  # The tracking number or link, read (Tracking), or nil.
  def tracking_info
    Tracking.new(tracking) if tracking
  end

  # "Sarah", or the typed name.
  def buyer_display_name
    user&.display_name || buyer_name
  end

  private

  def remember_wish
    return unless wish

    self.seen_name = wish.name
    self.seen_price_cents = wish.price_cents
    self.seen_link = wish.link
    self.seen_quantity = wish.quantity
  end

  def tracking_works
    problem = tracking_info&.problem
    errors.add(:base, "That tracking #{problem}.") if problem
  end

  def not_your_own_wish
    errors.add(:base, "That's on your own list! No peeking.") if wish && wish.user_id == user_id
  end

  def same_space
    errors.add(:base, "That wish isn't in your space.") if wish && user && wish.user.space_id != user.space_id
  end

  # An account or a typed name, never both; a typed name has to come from
  # someone (they're the one who can take it back).
  def one_buyer
    if user_id.nil? == buyer_name.nil?
      errors.add(:base, "Say who bought it.")
    elsif buyer_name && !recorded_by
      errors.add(:base, "Say who bought it.")
    end
  end

  # Whoever marks it for someone else is a buyer too: in the space, and not
  # the wish's owner (that would tell them it was bought).
  def recorder_fits
    return unless recorded_by && wish

    errors.add(:base, "That's on your own list! No peeking.") if wish.user_id == recorded_by_id
    errors.add(:base, "That wish isn't in your space.") if wish.user.space_id != recorded_by.space_id
  end
end
