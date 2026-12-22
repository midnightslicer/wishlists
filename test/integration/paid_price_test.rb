require "test_helper"

# What a buyer actually paid: optional, used in their own totals, and never
# shown to anyone else, least of all whoever the gift is for.
class PaidPriceTest < ActionDispatch::IntegrationTest
  setup do
    @sarah = users(:sarah)
    @member = users(:member)
    @socks = wishes(:socks) # $12, Sarah has 1 of 3
    @purchase = purchases(:sarah_socks)
  end

  test "what you paid replaces the list price in your totals, until you empty it" do
    sign_in @sarah
    get shopping_path
    assert_select ".shopping-subtotal", text: "$12"
    assert_select "#{wish_card(@socks)} .paid-line button", text: /Add what you paid/

    patch wish_purchase_path(@socks), params: { paid: "$1,015.50" }, headers: { "Referer" => shopping_url }
    assert_redirected_to shopping_url
    assert_equal 101_550, @purchase.reload.paid_cents
    assert @purchase.in_cart?, "it doesn't move the gift along"
    follow_redirect!
    assert_select ".shopping-subtotal", text: "$1,015.50"
    assert_select ".page-header strong", text: "$1,015.50"
    assert_select "#{wish_card(@socks)} .paid-line", text: /You paid \$1,015\.50/

    patch wish_purchase_path(@socks), params: { paid: " " }
    assert_nil @purchase.reload.paid_cents
    get shopping_path
    assert_select ".shopping-subtotal", text: "$12"
  end

  test "with several it's for each, and nothing (a gift card) counts as $0" do
    @purchase.update!(quantity: 2, paid_cents: 1550)
    sign_in @sarah
    get shopping_path
    assert_select "#{wish_card(@socks)} .paid-line", text: /You paid \$15\.50 each, \$31 in all/
    assert_select ".shopping-subtotal", text: "$31"

    patch wish_purchase_path(@socks), params: { paid: "0" }
    assert_equal 0, @purchase.reload.cost_cents
  end

  test "something unreadable or too much is refused, and keeps what was there" do
    @purchase.update!(paid_cents: 1550)
    sign_in @sarah
    [ "lots", "-5", "1000000" ].each do |typed|
      patch wish_purchase_path(@socks), params: { paid: typed }
      assert flash[:alert].present?, typed
      assert_equal 1550, @purchase.reload.paid_cents
    end
  end

  test "saving it isn't a new look at the wish" do
    travel(1.minute) { @socks.update!(price: "15") }
    sign_in @sarah
    travel(2.minutes) { patch wish_purchase_path(@socks), params: { paid: "15" } }
    assert @purchase.reload.wish_changed_since?
  end

  test "nobody else sees it or sets it" do
    @purchase.update!(paid_cents: 7777)
    sign_in users(:admin)
    get person_path(@member)
    assert_no_match "77.77", response.body
    patch wish_purchase_path(@socks), params: { paid: "1" }
    assert_response :not_found

    sign_in @member
    patch wish_purchase_path(@socks), params: { paid: "1" }
    assert_response :not_found
    [ wishes_path, edit_wish_path(@socks), root_path ].each do |path|
      get path
      assert_no_match "77.77", response.body
    end
    assert_equal 7777, @purchase.reload.paid_cents
  end

  test "once given, it's in the buyer's archive and not the receiver's" do
    @purchase.update!(paid_cents: 7777)
    sign_in @sarah
    post give_wish_purchase_path(@socks)
    get shopping_path
    assert_select ".gift-archive .status-chip", text: /You paid \$77\.77/

    sign_in @member
    get wishes_path
    assert_select ".gift-archive .wish-name", text: "Wool socks"
    assert_no_match "77.77", response.body
  end

  test "Got it keeps it for the buyer, and Put it back returns it" do
    @purchase.update!(paid_cents: 7777)
    gift = Gift.receive!(@socks, giver: @sarah)
    assert_equal 7777, gift.paid_cents
    sign_in @member
    get wishes_path
    assert_no_match "77.77", response.body
    assert_equal 7777, gift.put_back!.purchases.sole.paid_cents
  end
end
