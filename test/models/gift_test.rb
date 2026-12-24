require "test_helper"

class GiftTest < ActiveSupport::TestCase
  setup do
    @member, @sarah, @admin = users(:member), users(:sarah), users(:admin)
    @socks, @slippers = wishes(:socks), wishes(:slippers)
  end

  test "giving the last one takes the wish off, and keeps a copy" do
    gift = Gift.give!(buy(@slippers, @sarah))
    assert_not Wish.exists?(@slippers.id)
    assert_empty Purchase.where(wish_id: @slippers.id)
    gift.reload
    assert_equal [ "Fuzzy slippers", 2499, @member, @sarah, "Sarah", nil ],
                 [ gift.name, gift.price_cents, gift.user, gift.giver, gift.giver_name, gift.wish_id ]
    assert gift.bought?
    assert_equal "example.com", gift.link_host
  end

  test "giving some leaves the rest on the list, and doesn't tell other buyers it changed" do
    others = buy(@socks, @admin)
    Gift.give!(purchases(:sarah_socks))
    assert_equal 2, @socks.reload.quantity
    assert @socks.listed?
    assert_not others.reload.wish_changed_since?
    assert_equal 1, WishStatus.new(@socks, viewer: @admin).remaining
  end

  test "giving twice counts once" do
    purchase = purchases(:sarah_socks)
    Gift.give!(purchase)
    assert_no_difference("Gift.count") { assert_nil Gift.give!(purchase) }
    assert_equal 2, @socks.reload.quantity
  end

  test "someone else who bought it too keeps it on their shopping" do
    @slippers.update!(quantity: 2)
    mine, theirs = buy(@slippers, @sarah), buy(@slippers, @admin)
    @slippers.update!(quantity: 1)
    Gift.give!(mine)
    assert_not @slippers.reload.listed?
    Gift.give!(theirs.reload)
    assert_not Wish.exists?(@slippers.id)
  end

  test "received from the person who bought it: their purchase is done, and it's in both archives" do
    buy(@slippers, @sarah)
    gift = Gift.receive!(@slippers, giver: @sarah)
    assert gift.reload.bought?
    assert_empty @sarah.purchases.where(wish_id: @slippers.id)
    assert_not Wish.exists?(@slippers.id)
  end

  test "received from someone who hadn't bought it here is only the receiver's note" do
    gift = Gift.receive!(@slippers, giver: @sarah)
    assert_not gift.reload.bought?
    assert_empty @sarah.gifts_given.bought
  end

  test "received from a typed name finishes that name's purchase" do
    Purchase.create!(wish: @slippers, buyer_name: "Nana", recorded_by: @admin)
    assert_equal "nana", Gift.receive!(@slippers, giver_name: "nana").giver_display_name
    assert_empty Purchase.where(wish_id: @slippers.id)
  end

  test "received without saying who, then given: one gift, now with a name" do
    purchase = buy(@slippers, @sarah)
    gift = Gift.receive!(@slippers)
    assert_nil gift.giver_display_name
    assert Purchase.exists?(purchase.id), "still on Sarah's shopping"
    assert_no_difference("Gift.count") { Gift.give!(purchase) }
    assert_equal "Sarah", gift.reload.giver_display_name
    assert gift.bought?
    assert_not Wish.exists?(@slippers.id)
  end

  test "putting it back brings the buyer's purchase back as it was" do
    purchase = buy(@slippers, @sarah)
    purchase.update!(progress: :ordered, tracking: "1Z999AA10123456784")
    purchase.update_columns(created_at: Time.utc(2026, 11, 20), updated_at: Time.utc(2026, 11, 21))
    before = details(purchase.reload)
    back = Gift.receive!(@slippers, giver: @sarah).put_back!
    again = back.purchases.sole
    assert_equal before, details(again)
    assert_not again.wish_changed_since?
    assert_equal 0, Gift.count
  end

  test "putting some back" do
    back = Gift.receive!(@socks, quantity: 1, giver: @sarah).put_back!
    assert_equal [ @socks.id, 3 ], [ back.id, back.reload.quantity ]
    assert_equal 1, back.purchases.sole.quantity
  end

  test "a wish put back lands in the same place whether or not someone had bought it" do
    results = [ true, false ].map do |bought|
      wish = @member.wishes.create!(name: "Kite", price: "20")
      last = @member.wishes.create!(name: "Lamp", price: "30")
      buy(wish, @sarah) if bought
      back = Gift.receive!(wish).put_back! # doesn't say who, so Sarah's purchase stays
      assert_equal (bought ? 1 : 0), back.purchases.count
      assert_not Wish.exists?(wish.id)
      assert_equal back, @member.listed_wishes.reload.last
      [ back, last ].each(&:destroy!)
      back.id > wish.id
    end
    assert_equal [ true, true ], results
  end

  test "a gift the buyer gave, or has since confirmed, can't be put back" do
    assert_nil Gift.give!(purchases(:sarah_socks)).put_back!
    purchase = buy(@slippers, @sarah)
    gift = Gift.receive!(@slippers)
    Gift.give!(purchase)
    assert_nil gift.reload.put_back!
    assert_equal 2, Gift.count
  end

  test "receiving twice counts once" do
    Gift.receive!(@slippers)
    assert_no_difference("Gift.count") { assert_nil Gift.receive!(@slippers) }
  end

  test "deleting a giver keeps the receiver's record; deleting the receiver removes it" do
    gift = Gift.give!(buy(@slippers, @sarah))
    @sarah.destroy!
    assert_equal "Sarah", gift.reload.giver_display_name
    @member.destroy!
    assert_not Gift.exists?(gift.id)
  end

  test "Christmas gifts are given at the end of January" do
    assert_nil due("2026-10-31")
    assert_equal "2027-01-31", due("2026-11-01")
    assert_equal "2027-01-31", due("2026-12-25")
    assert_nil due("2026-12-26")
  end

  test "a gift still in the cart isn't given on its own, except a typed name's" do
    bought = { wish: @slippers, created_at: Time.utc(2026, 12, 1) }
    assert_nil Purchase.new(**bought, user: @sarah).gives_itself_on
    assert_equal Date.new(2027, 1, 31), Purchase.new(**bought, buyer_name: "Nana", recorded_by: @admin).gives_itself_on
  end

  test "birthday gifts are given 30 days after the birthday" do
    @member.update!(birthday: "1990-06-30")
    assert_nil due("2026-04-30")
    assert_equal "2026-07-30", due("2026-05-01")
    assert_equal "2026-07-30", due("2026-06-30")
    assert_nil due("2026-07-01")
  end

  test "changing your birthday never brings a gift forward" do
    @member.update!(birthday: "1990-12-15")
    purchase = Purchase.create!(wish: @slippers, user: @sarah, progress: :wrapped, created_at: Time.utc(2026, 10, 20, 12))
    @member.update!(birthday: "1990-10-25")
    assert_no_difference("Gift.count") { GiveDueGiftsJob.perform_now(Date.new(2026, 12, 23)) }
    assert_equal Date.new(2027, 1, 14), purchase.reload.gives_itself_on

    @member.update!(birthday: nil)
    assert_equal Date.new(2027, 1, 14), purchase.reload.gives_itself_on
  end

  test "a birthday added after a gift was bought doesn't give it away" do
    @member.update!(birthday: nil)
    purchase = Purchase.create!(wish: @slippers, user: @sarah, progress: :wrapped, created_at: Time.utc(2026, 9, 20, 12))
    @member.update!(birthday: "1990-10-25")
    assert_nil purchase.reload.gives_itself_on
  end

  test "for a birthday near Christmas, the later day wins so nothing's given away early" do
    @member.update!(birthday: "1990-11-10")
    assert_equal "2026-12-10", due("2026-10-20")
    assert_equal "2027-01-31", due("2026-11-05")
    @member.update!(birthday: "1990-01-15")
    assert_equal "2027-02-14", due("2026-12-01")
    @member.update!(birthday: "1990-12-28")
    assert_equal "2027-01-31", due("2026-12-01")
  end

  private

  def details(purchase) = purchase.attributes.except("id", "wish_id")

  def buy(wish, user) = Purchase.create!(wish:, user:)

  def due(bought_on)
    purchase = Purchase.create!(wish: @slippers.reload, user: @sarah, progress: :ordered, created_at: Time.zone.parse(bought_on).noon)
    purchase.reload.gives_itself_on&.iso8601.tap { purchase.destroy! }
  end
end
