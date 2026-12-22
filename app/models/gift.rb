# A gift that's been given: the archive. It shows in two places and nowhere
# else: to whoever got it (`user`), on My list, and to whoever bought it
# (`giver`, when `bought`), on Shopping.
#
# "Given" is the one way a buyer shows the receiver anything. It gets here by:
#   * the buyer tapping Given on Shopping, or the calendar doing it for them
#     (GiveDueGiftsJob): Gift.give!
#   * the receiver saying they got something, for people who don't keep up
#     with the app or aren't on it: Gift.receive!. Who it's from is their own
#     note; it can be left blank.
#
# It's a copy of the wish, so My list can show it without ever looking at
# purchases (see "The surprise rule" in AGENTS.md).
#
# `paid_cents` is what the buyer paid for each one, kept for their archive.
# Never show it to the receiver.
class Gift < ApplicationRecord
  include LinkHost

  belongs_to :user
  belongs_to :giver, class_name: "User", optional: true
  belongs_to :wish, optional: true # only while the wish is around

  # Really bought by `giver` in the app, so it belongs in their archive too.
  # What someone writes down about where a gift came from is theirs alone.
  scope :bought, -> { where(bought: true) }
  scope :newest_first, -> { order(given_on: :desc, id: :desc) }

  normalizes :giver_name, with: ->(name) { name.squish.presence }

  validates :name, :price_cents, :given_on, presence: true
  validates :giver_name, length: { maximum: 60 }
  validates :quantity, numericality: { only_integer: true, greater_than: 0 }

  # The buyer gave it. Returns the Gift, or nil if the purchase is already
  # gone (a double tap, or the calendar got there first).
  def self.give!(purchase, on: Date.current)
    transaction do
      purchase = Purchase.find_by(id: purchase.id) or next
      wish = purchase.wish
      from = { giver: purchase.user, giver_name: purchase.buyer_display_name, bought: purchase.user_id.present?,
               paid_cents: purchase.paid_cents }

      # They'd already said they got it, without picking who from: fill that
      # in rather than listing the same gift twice.
      if (gift = already_received(wish, purchase))
        gift.update!(from.merge(received: false))
        purchase.destroy!
        wish.destroy! if !wish.listed? && !wish.purchases.exists?
      else
        gift = create!(copy_of(wish).merge(from, quantity: purchase.quantity, given_on: on))
        purchase.destroy!
        wish.got!(purchase.quantity)
      end
      gift
    end
  end

  # The receiver says they got it, from `giver` (someone in their space), a
  # typed `giver_name`, or neither. If that person had bought it, their
  # purchase is done with too. Nothing here tells the receiver whether they
  # had: the record they see is the same either way. Returns nil if there
  # aren't that many left on the list (a double tap).
  def self.receive!(wish, quantity: 1, giver: nil, giver_name: nil)
    transaction do
      wish = Wish.listed.find_by(id: wish.id)
      next if wish.nil? || quantity > wish.quantity

      gift = create!(copy_of(wish).merge(quantity:, giver:, giver_name: giver&.display_name || giver_name,
                                          given_on: Date.current, received: true))
      theirs = if giver
        wish.purchases.where(user: giver)
      elsif gift.giver_name
        wish.purchases.where(user_id: nil).where("lower(buyer_name) = ?", gift.giver_name.downcase)
      else
        Purchase.none
      end
      if (purchase = theirs.first)
        gift.update!(bought: giver.present?, paid_cents: purchase.paid_cents, used_purchase: remember(purchase, quantity))
        purchase.used_up!(quantity)
      end
      wish.got!(quantity)
      gift
    end
  end

  # "Put it back": the receiver hadn't got it after all. Only for ones they
  # wrote down themselves. A wish that had come off the list always comes
  # back as a new one at the end, even if buyers had kept the old one going:
  # where it lands (or its id) mustn't tell its owner that anyone had.
  def put_back!
    transaction do
      gift = user.gifts_received.find_by(id:, received: true) or next
      old = gift.wish
      if old&.listed?
        back = old
        back.update_columns(quantity: [ back.quantity + quantity, Wish::MAX_QUANTITY ].min, updated_at: Time.current)
        back.purchases.where.not(seen_quantity: nil).update_all([ "seen_quantity = seen_quantity + ?", quantity ])
      else
        back = user.wishes.create!(name:, price_cents:, link:, quantity:)
        if old
          old.purchases.update_all(wish_id: back.id)
          old.gifts.update_all(wish_id: back.id)
          old.reload.destroy!
        end
      end
      restore_purchase(back)
      gift.reload.destroy!
      back
    end
  end

  # "Sarah", the name typed in, or nil.
  def giver_display_name
    giver&.display_name || giver_name
  end

  def self.copy_of(wish)
    { user: wish.user, wish:, name: wish.name, price_cents: wish.price_cents, link: wish.link }
  end
  private_class_method :copy_of

  def self.remember(purchase, quantity)
    purchase.attributes.except("id", "wish_id").merge("quantity" => [ quantity, purchase.quantity ].min)
  end
  private_class_method :remember

  def self.already_received(wish, purchase)
    where(wish:, bought: false, giver_id: nil, quantity: purchase.quantity)
      .find { |gift| gift.giver_name.nil? || gift.giver_name.casecmp?(purchase.buyer_display_name) }
  end
  private_class_method :already_received

  private

  # The buyer's purchase, as it was: still theirs to give.
  def restore_purchase(wish)
    was = used_purchase or return
    was = was.merge("recorded_by_id" => nil) unless User.exists?(was["recorded_by_id"])
    return unless was["user_id"] ? User.exists?(was["user_id"]) : was["recorded_by_id"]

    same_buyer = wish.purchases.find_by(was.slice("user_id", "buyer_name").merge(was["user_id"] ? {} : was.slice("recorded_by_id")))
    if same_buyer
      same_buyer.update_columns(quantity: same_buyer.quantity + was["quantity"])
    else
      # Straight in, keeping its dates (Purchase#occasion) and what they saw.
      Purchase.insert!(was.merge("wish_id" => wish.id), record_timestamps: false)
    end
  end
end
