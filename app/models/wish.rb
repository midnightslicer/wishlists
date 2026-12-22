# Something on someone's wishlist: a name and a price, maybe a link, and how
# many they'd like (one unless they say otherwise).
#
# Its purchases are the surprise: they're shown to everyone in the space
# except the wish's owner. Nothing the owner can see (their list, the
# home page, the edit form, flashes) depends on them, so keep it that way:
# never render `purchases` or anything computed from them on a page that
# might be the owner's (`visible_to_buyers?`, `WishStatus`).
class Wish < ApplicationRecord
  MAX_PRICE_CENTS = 100_000_000 # $1,000,000
  MAX_QUANTITY = 99
  # A site name with a dot and a real-looking ending ("shop.example.co.uk",
  # "xn--bcher-kva.de"), so a typed word like "hello" isn't taken for a link.
  WEB_HOST = /\A(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+(?:[a-z]{2,}|xn--[a-z0-9-]+)\z/i

  include LinkHost

  belongs_to :user
  has_many :purchases, dependent: :delete_all
  # Given ones (the archive) are copies: they stay when the wish goes.
  has_many :gifts, dependent: :nullify

  # On the owner's list. Removed ones live on only in buyers' shopping lists.
  scope :listed, -> { where(removed_at: nil) }
  # The owner's order (they drag it on My list); new wishes go at the end.
  scope :in_list_order, -> { order(:position, :created_at, :id) }

  normalizes :name, with: ->(name) { name.squish }
  # People type "amazon.com/kite", not "https://amazon.com/kite": a link with
  # no scheme gets https://. One that has a scheme (even javascript:) is kept
  # as typed, so validation still turns away anything that isn't http(s).
  # A scheme has no dot, so "example.com:8080/x" counts as having none.
  normalizes :link, with: ->(link) {
    link = link.strip.presence
    link && (link.match?(/\A[a-z][a-z0-9+\-]*:/i) ? link : "https://#{link.delete_prefix("//")}")
  }

  validates :name, presence: true, length: { maximum: 200 }
  # One message for a price: unreadable (price_was_readable), else missing
  # or out of range.
  validates :price_cents, presence: true, unless: -> { @price_unreadable }
  validates :price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than: MAX_PRICE_CENTS,
                                          message: "should be less than $1,000,000" }, allow_nil: true
  validates :quantity, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_QUANTITY }
  validates :link, length: { maximum: 2000 }, allow_nil: true
  validate :link_is_a_web_address
  validate :price_was_readable

  before_validation { self.quantity = 1 if quantity.blank? }
  before_save :stamp_change
  before_create { self.position = (user.wishes.maximum(:position) || -1) + 1 if user }

  # Puts the owner's listed wishes in the order of `ids`. Ids that aren't
  # theirs are ignored; any of theirs left out keep their order, after.
  # Not a change buyers need flagging, so it skips `changed_at`.
  def self.arrange(user, ids)
    wishes = user.listed_wishes.to_a
    by_id = wishes.index_by(&:id)
    chosen = Array(ids).filter_map { |id| by_id.delete(id.to_i) }.uniq
    (chosen + by_id.values).each_with_index do |wish, index|
      wish.update_column(:position, index) unless wish.position == index
    end
  end

  # The form's price box: "25", "$25.99", "1,200.50". Blank stays blank so
  # "can't be blank" shows; anything unreadable is an error, not $0.
  def price
    return @price_input if defined?(@price_input)

    price_cents && format("%.2f", price_cents / 100.0)
  end

  def price=(value)
    @price_input = value.to_s
    cleaned = @price_input.delete("$,  ")
    self.price_cents =
      if cleaned.empty? then nil
      elsif cleaned.match?(/\A\d+(\.\d{0,2})?\z|\A\.\d{1,2}\z/) then (BigDecimal(cleaned.sub(/\A\./, "0.")) * 100).to_i
      else @price_unreadable = true
           nil
      end
  end

  def listed?
    removed_at.nil?
  end

  # The owner takes it off their list. If nobody bought it, it goes; if
  # someone did, it's kept for their shopping list. Either way the owner sees
  # the same thing, so this can't tell them it had been bought.
  def take_off_list!
    if purchases.exists?
      update_columns(removed_at: Time.current, updated_at: Time.current)
    else
      destroy!
    end
  end

  # `count` of them have been given (Gift): that many fewer to want, and the
  # last one takes it off the list. Not the owner changing their mind, so
  # it skips `changed_at` and keeps other buyers' "changed since" quiet.
  def got!(count)
    if !listed?
      destroy! unless purchases.exists?
    elsif count >= quantity
      take_off_list!
    else
      update_columns(quantity: quantity - count, updated_at: Time.current)
      purchases.where.not(seen_quantity: nil).update_all([ "seen_quantity = MAX(seen_quantity - ?, 1)", count ])
    end
  end

  private

  def link_is_a_web_address
    return if link.blank?

    uri = URI.parse(link)
    if !uri.is_a?(URI::HTTP) || uri.host.blank?
      errors.add(:link, "must start with http:// or https://")
    elsif !WEB_HOST.match?(uri.host)
      errors.add(:link, "doesn't look like a web address, like amazon.com/kite")
    end
  rescue URI::InvalidURIError
    errors.add(:link, "isn't a web address we can open")
  end

  def price_was_readable
    errors.add(:price, "should be a number, like 24.99") if @price_unreadable
  end

  def stamp_change
    return unless persisted? && (will_save_change_to_name? || will_save_change_to_price_cents? ||
                                 will_save_change_to_link? || will_save_change_to_quantity?)

    self.changed_at = Time.current
  end
end
