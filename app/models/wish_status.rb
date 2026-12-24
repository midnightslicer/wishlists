# What a buyer sees about one wish: who bought how many, and how many are
# still up for grabs. Never build one for the wish's owner (see Wish).
#
#   status = WishStatus.new(wish, viewer: current_user)
#   status.remaining      # => 1
#   status.mine           # => the viewer's Purchase, or nil
class WishStatus
  attr_reader :wish, :viewer

  def initialize(wish, viewer:)
    raise ArgumentError, "a wish's owner never sees who bought it" if wish.user_id == viewer.id

    @wish = wish
    @viewer = viewer
  end

  # Purchases, preloaded with their buyers where the page loaded them. A
  # status is for one look at the wish: make a new one after buying.
  def purchases
    @purchases ||= wish.purchases.sort_by(&:created_at)
  end

  def bought
    purchases.sum(&:quantity)
  end

  def remaining
    [ wish.quantity - bought, 0 ].max
  end

  def all_bought?
    remaining.zero?
  end

  def some_bought?
    bought.positive? && !all_bought?
  end

  def mine
    purchases.find { |purchase| purchase.user_id == viewer.id }
  end

  # Most someone could say they bought now: what's left, plus what they
  # already have down.
  def max_for_viewer
    remaining + (mine&.quantity || 0)
  end

  # "You", "Sarah", "Sarah and Jim".
  def buyer_names
    purchases.map { |purchase| purchase.user_id == viewer.id ? "you" : purchase.buyer_display_name }
  end
end
