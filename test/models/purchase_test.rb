require "test_helper"

class PurchaseTest < ActiveSupport::TestCase
  test "you can't buy from your own list or another space's" do
    assert_not Purchase.new(wish: wishes(:socks), user: users(:member)).valid?
    assert_not Purchase.new(wish: wishes(:olivias_book), user: users(:sarah)).valid?
    assert Purchase.new(wish: wishes(:slippers), user: users(:sarah)).valid?
  end

  test "status counts what's left" do
    status = WishStatus.new(wishes(:socks), viewer: users(:admin))
    assert_equal [ 1, 2 ], [ status.bought, status.remaining ]
    assert status.some_bought?
    assert_nil status.mine
    assert_equal 2, status.max_for_viewer
    assert_equal 3, WishStatus.new(wishes(:socks), viewer: users(:sarah)).max_for_viewer
  end

  test "remembers the wish as bought, and what changed since" do
    slippers = wishes(:slippers)
    purchase = Purchase.create!(wish: slippers, user: users(:sarah))
    assert_empty purchase.wish_changes
    assert_not purchase.wish_changed_since?

    slippers.update!(quantity: 2)
    purchase.reload
    assert purchase.wish_changed_since?
    assert_equal [ [ :quantity, 1, 2 ] ], purchase.wish_changes.map { |change| [ change.field, change.was, change.now ] }

    purchase.update!(quantity: 2) # buying again means you've seen it
    assert_not purchase.reload.wish_changed_since?
  end

  test "a purchase from before details were kept still flags a change, without saying what" do
    purchase = purchases(:sarah_socks)
    assert_not purchase.seen_details?
    travel(1.minute) { purchase.wish.update!(price: "15") }
    assert purchase.reload.wish_changed_since?
    assert_empty purchase.wish_changes
  end
end
