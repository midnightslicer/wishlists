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
    assert_select "#{card} .progress-step", count: 4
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
end
