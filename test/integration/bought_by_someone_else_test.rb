require "test_helper"

# "Nana bought this": marking a gift as bought by someone else in the space,
# for someone who doesn't use the app. It's theirs: on their shopping, in
# their total, not yours.
class BoughtBySomeoneElseTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:admin)   # marks it
    @sarah = users(:sarah)   # bought it (Nana)
    @member = users(:member) # it's for them
    @slippers = wishes(:slippers)
    @socks = wishes(:socks) # Sarah has 1 of 3
  end

  test "marking a gift as someone else's puts it on their shopping, not yours" do
    sign_in @admin
    get person_path(@member)
    assert_select "#{wish_card(@slippers)} details.bought-by-other select[name=buyer_id] option", text: "Sarah"
    assert_select "#{wish_card(@slippers)} details.bought-by-other select[name=buyer_id] option", text: "Admin User", count: 0
    assert_select "#{wish_card(@slippers)} details.bought-by-other select[name=buyer_id] option", text: "Member User", count: 0

    post wish_purchase_path(@slippers), params: { buyer_id: @sarah.id }, headers: { "Referer" => person_url(@member) }
    purchase = @slippers.purchases.sole
    assert_equal [ @sarah, @admin, 1 ], [ purchase.user, purchase.recorded_by, purchase.quantity ]
    follow_redirect!
    assert_select ".flash-notice", text: /Sarah is getting Fuzzy slippers. It counts toward Sarah's shopping, not yours./
    assert_select "#{wish_card(@slippers)} .wish-status", text: /Bought by Sarah/
    assert_select "#{wish_card(@slippers)} .wish-status", text: /You marked it for Sarah/
    assert_select "#{wish_card(@slippers)} button", text: /Never mind Sarah's/

    get shopping_path
    assert_select "h1 + p", count: 0 # nothing of your own: no total
    assert_select ".shopping-for-others .shopping-person", text: /Sarah's shopping/
    assert_select ".shopping-for-others .shopping-subtotal", text: "$#{format('%.2f', @slippers.price_cents / 100.0)}"
    assert_select ".shopping-for-others #{wish_card(@slippers)}"

    sign_in @sarah
    get shopping_path
    assert_select ".page-header p", text: /2 gifts/
    assert_select "#{wish_card(@slippers)} .wish-status", text: /You're getting this \(Admin User marked it\)/
  end

  test "it adds to what they already have, and can't go past what's left" do
    sign_in @admin
    post wish_purchase_path(@socks), params: { buyer_id: @sarah.id, quantity: 3 }
    assert_equal "Only 2 left to buy for Wool socks.", flash[:alert]
    post wish_purchase_path(@socks), params: { buyer_id: @sarah.id, quantity: 2 }
    assert_equal 3, @socks.purchases.find_by(user: @sarah).quantity
    post wish_purchase_path(@socks), params: { buyer_id: @sarah.id, quantity: 0 }
    assert_equal 3, @socks.purchases.find_by(user: @sarah).quantity
  end

  test "never mind takes back only what you marked" do
    sign_in @admin
    delete wish_purchase_path(@socks), params: { buyer_id: @sarah.id } # Sarah's own
    assert @socks.purchases.exists?(user: @sarah)

    post wish_purchase_path(@slippers), params: { buyer_id: @sarah.id }
    delete wish_purchase_path(@slippers), params: { buyer_id: @sarah.id }
    assert_not @slippers.purchases.exists?
  end

  test "you can't mark it as bought by its owner, or someone in another space" do
    sign_in @admin
    [ @member, users(:outsider) ].each do |buyer|
      post wish_purchase_path(@slippers), params: { buyer_id: buyer.id }
      assert_response :not_found
    end
    assert_not @slippers.purchases.exists?
  end

  test "the owner still sees nothing" do
    sign_in @admin
    post wish_purchase_path(@slippers), params: { buyer_id: @sarah.id }

    sign_in @member
    [ root_path, wishes_path, shopping_path ].each do |path|
      get path
      assert_no_match(/Bought by|marked|You're getting/i, Nokogiri::HTML(response.body).at("main").text, path)
    end
  end

  test "deleting whoever marked it keeps the purchase" do
    sign_in @admin
    post wish_purchase_path(@slippers), params: { buyer_id: @sarah.id }
    @admin.destroy!
    assert_nil @slippers.purchases.sole.recorded_by_id
  end
end
