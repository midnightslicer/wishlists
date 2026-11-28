# "I bought this": someone in the wish owner's space has bought (some of)
# it. Shown to everyone in the space but the owner, so nobody buys the same
# gift twice and the owner still gets a surprise.
class Purchase < ApplicationRecord
  belongs_to :wish
  belongs_to :user

  validates :quantity, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: Wish::MAX_QUANTITY }
  validates :wish_id, uniqueness: { scope: :user_id }
  validate :not_your_own_wish
  validate :same_space

  # Buying (or changing how many) is when you last looked at the wish.
  before_save :remember_wish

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

  private

  def remember_wish
    return unless wish

    self.seen_name = wish.name
    self.seen_price_cents = wish.price_cents
    self.seen_link = wish.link
    self.seen_quantity = wish.quantity
  end

  def not_your_own_wish
    errors.add(:base, "That's on your own list! No peeking.") if wish && wish.user_id == user_id
  end

  def same_space
    errors.add(:base, "That wish isn't in your space.") if wish && user && wish.user.space_id != user.space_id
  end
end
