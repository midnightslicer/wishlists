require "test_helper"

# On Shopping, each gift you're getting moves along: In cart, Ordered,
# Arrived, Wrapped. Only the buyer's; the wish's owner never sees it.
class GiftProgressTest < ActionDispatch::IntegrationTest
  setup do
    @sarah = users(:sarah)
    @admin = users(:admin)
    @socks = wishes(:socks) # Sarah has 1 of 3
    @purchase = purchases(:sarah_socks)
  end

  test "a new gift starts in the cart, and moves along from Shopping" do
    sign_in @sarah
    get shopping_path
    card = wish_card(@socks)
    assert_select "#{card} .progress-step", count: 5
    assert_select "#{card} .progress-step[aria-pressed=true]", text: "In cart"
    assert_select ".progress-summary li", text: /1 to order/

    patch wish_purchase_path(@socks), params: { progress: "ordered" }, headers: { "Referer" => shopping_url }
    assert_redirected_to shopping_url
    assert @purchase.reload.ordered?
    follow_redirect!
    assert_select ".flash-notice", text: /Ordered: Wool socks/
    assert_select "#{card} .progress-step[aria-pressed=true]", text: "Ordered"
    assert_select "#{card} .progress-step.is-done", count: 2
    assert_select ".progress-summary li", text: /1 on the way/

    patch wish_purchase_path(@socks), params: { progress: "wrapped" }
    assert @purchase.reload.wrapped?
  end

  test "on someone's list, your chip says how far along it is" do
    @purchase.update!(progress: :arrived)
    sign_in @sarah
    get person_path(users(:member))
    assert_select "#{wish_card(@socks)} .wish-status", text: /You're getting this: arrived/
    assert_select "#{wish_card(@socks)} .progress-steps", count: 0
  end

  test "moving it along isn't a new look at the wish" do
    travel(1.minute) { @socks.update!(price: "15") }
    sign_in @sarah
    travel(2.minutes) { patch wish_purchase_path(@socks), params: { progress: "ordered" } }
    assert @purchase.reload.wish_changed_since?
  end

  test "getting more of it puts it back in the cart" do
    @purchase.update!(progress: :wrapped)
    sign_in @sarah
    post wish_purchase_path(@socks), params: { quantity: 1 }
    assert_equal 2, @purchase.reload.quantity
    assert @purchase.in_cart?
  end

  test "only your own: not someone else's, and not a made-up step" do
    sign_in @admin
    patch wish_purchase_path(@socks), params: { progress: "ordered" }
    assert_response :not_found
    patch wish_purchase_path(@socks), params: { progress: "ordered", purchase_id: @purchase.id }
    assert_response :not_found
    assert @purchase.reload.in_cart?

    sign_in @sarah
    patch wish_purchase_path(@socks), params: { progress: "shipped" }
    assert_response :not_found
    assert @purchase.reload.in_cart?
  end

  test "a gift you marked for someone else isn't on your Shopping" do
    sign_in @admin
    post wish_purchase_path(wishes(:slippers)), params: { buyer: @sarah.id }
    get shopping_path
    assert_select wish_card(wishes(:slippers)), count: 0
    assert_select ".progress-summary", count: 0

    sign_in @sarah
    get shopping_path
    assert_select "#{wish_card(wishes(:slippers))} .progress-step[aria-pressed=true]", text: "In cart"
  end

  test "a tracking number becomes a link on Shopping, and moves it to Ordered" do
    sign_in @sarah
    patch wish_purchase_path(@socks), params: { tracking: "1z999aa10123456784" }, headers: { "Referer" => shopping_url }
    assert_redirected_to shopping_url
    @purchase.reload
    assert_equal [ "1Z999AA10123456784", "ordered" ], [ @purchase.tracking, @purchase.progress ]
    follow_redirect!
    assert_select ".flash-notice", text: /Tracking saved for Wool socks/
    assert_select "#{wish_card(@socks)} a.tracking-link[href=?][rel~=noreferrer]", "https://www.ups.com/track?tracknum=1Z999AA10123456784",
                  text: /UPS 1Z999AA10123456784/

    patch wish_purchase_path(@socks), params: { tracking: "" }
    assert_nil @purchase.reload.tracking
    assert @purchase.ordered?, "taking it off doesn't move it back"
  end

  test "a number we don't recognise is shown to copy; arrived gifts keep theirs" do
    @purchase.update!(tracking: "TBA123456", progress: :arrived)
    sign_in @sarah
    get shopping_path
    assert_select "#{wish_card(@socks)} .tracking-copy code", text: "TBA123456"
    assert_select "#{wish_card(@socks)} a.tracking-link", count: 0
  end

  test "Add tracking only while it's in the cart or ordered" do
    @purchase.update!(progress: :wrapped)
    sign_in @sarah
    get shopping_path
    assert_select "#{wish_card(@socks)} .tracking-line:not(.paid-line)", count: 0
  end

  test "a link that isn't a web address is refused" do
    sign_in @sarah
    patch wish_purchase_path(@socks), params: { tracking: "javascript:alert(1)" }
    assert_match(/http/, flash[:alert])
    assert_nil @purchase.reload.tracking
    assert @purchase.in_cart?
  end

  test "only your own gift's tracking" do
    sign_in @admin
    patch wish_purchase_path(@socks), params: { tracking: "1Z999AA10123456784" }
    assert_response :not_found
    assert_nil @purchase.reload.tracking
  end
end
