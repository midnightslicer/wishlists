require "test_helper"

# "Bought" asks who: you, someone else in the space, or a typed name
# ("Nana", who doesn't use the app). Anyone but you, it's theirs: not on
# your shopping or in your total.
class BoughtBySomeoneElseTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:admin)   # marks it
    @sarah = users(:sarah)   # has an account
    @member = users(:member) # it's for them
    @slippers = wishes(:slippers)
    @socks = wishes(:socks) # Sarah has 1 of 3
  end

  test "one Bought button, asking you, others in the space, or a typed name" do
    sign_in @admin
    get person_path(@member)
    card = wish_card(@slippers)
    assert_select "#{card} .wish-actions > button[popovertarget]", text: "Bought", count: 1
    assert_select "#{card} .buy-popover select[name=buyer] option[selected]", text: "Me"
    assert_select "#{card} .buy-popover select[name=buyer] option[value=?]", @sarah.id.to_s, text: "Sarah"
    assert_select "#{card} .buy-popover select[name=buyer] option[value=?]", @member.id.to_s, count: 0
    assert_select "#{card} .buy-popover select[name=buyer] option[value=name]", text: "Someone else…"
    assert_select "#{card} .buy-popover [hidden] input[type=text][name=buyer_name]"
  end

  test "Bought for yourself is yours" do
    sign_in @admin
    post wish_purchase_path(@slippers), params: { buyer: "me" }
    purchase = @slippers.purchases.sole
    assert_equal [ @admin, nil ], [ purchase.user, purchase.recorded_by ]
    assert_match(/You're getting Fuzzy slippers/, flash[:notice])
  end

  test "marking a gift as someone else's puts it on their shopping, not yours" do
    sign_in @admin
    post wish_purchase_path(@slippers), params: { buyer: @sarah.id }, headers: { "Referer" => person_url(@member) }
    purchase = @slippers.purchases.sole
    assert_equal [ @sarah, @admin, 1 ], [ purchase.user, purchase.recorded_by, purchase.quantity ]
    follow_redirect!
    assert_select ".flash-notice", text: /Sarah is getting Fuzzy slippers. It counts toward Sarah's shopping, not yours./
    assert_select "#{wish_card(@slippers)} .wish-status", text: /Bought by Sarah/
    assert_select "#{wish_card(@slippers)} .wish-status", text: /You marked it for Sarah/
    assert_select "#{wish_card(@slippers)} button", text: /Never mind Sarah's/

    get shopping_path
    assert_select ".page-header p", count: 0 # nothing of your own: no total
    assert_select ".shopping-for-others .shopping-person", text: /Sarah's shopping/
    assert_select ".shopping-for-others .shopping-subtotal", text: "$#{format('%.2f', @slippers.price_cents / 100.0)}"
    assert_select ".shopping-for-others #{wish_card(@slippers)}"

    sign_in @sarah
    get shopping_path
    assert_select ".page-header p", text: /2 gifts/
    assert_select "#{wish_card(@slippers)} .wish-status", text: /You're getting this \(Admin User marked it\)/
  end

  test "a typed name: bought by them, kept out of your total, yours to take back" do
    sign_in @admin
    post wish_purchase_path(@socks), params: { buyer: "name", buyer_name: "  Nana ", quantity: 1 }
    assert_match(/Nana is getting Wool socks. It counts toward Nana's shopping, not yours./, flash[:notice])
    nana = @socks.purchases.find_by(buyer_name: "Nana")
    assert_equal [ nil, @admin, 1 ], [ nana.user, nana.recorded_by, nana.quantity ]

    post wish_purchase_path(@socks), params: { buyer: "name", buyer_name: "nana" } # same person, any case
    assert_equal 2, nana.reload.quantity
    assert_equal 3, WishStatus.new(@socks, viewer: @admin).bought

    get person_path(@member)
    assert_select "#{wish_card(@socks)} .wish-status", text: /Bought by Sarah and Nana \(2\)/
    get shopping_path
    assert_select ".page-header p", count: 0
    assert_select ".shopping-for-others .shopping-person", text: /Nana's shopping/

    sign_in @sarah # everyone else sees Nana too
    get person_path(@member)
    assert_select "#{wish_card(@socks)} .wish-status", text: /Bought by Nana \(2\)/

    sign_in @admin
    delete wish_purchase_path(@socks), params: { purchase_id: nana.id }
    assert_not Purchase.exists?(nana.id)
  end

  test "a typed name can't be blank" do
    sign_in @admin
    post wish_purchase_path(@slippers), params: { buyer: "name", buyer_name: "   " }
    assert_equal "Type who bought it.", flash[:alert]
    assert_not @slippers.purchases.exists?
  end

  test "it adds to what they already have, and can't go past what's left" do
    sign_in @admin
    post wish_purchase_path(@socks), params: { buyer: @sarah.id, quantity: 3 }
    assert_equal "Only 2 left to buy for Wool socks.", flash[:alert]
    post wish_purchase_path(@socks), params: { buyer: @sarah.id, quantity: 2 }
    assert_equal 3, @socks.purchases.find_by(user: @sarah).quantity
    post wish_purchase_path(@socks), params: { buyer: @sarah.id, quantity: 0 }
    assert_equal 3, @socks.purchases.find_by(user: @sarah).quantity
  end

  test "never mind takes back only what you marked" do
    sign_in @admin
    delete wish_purchase_path(@socks), params: { purchase_id: purchases(:sarah_socks).id } # Sarah's own
    assert Purchase.exists?(purchases(:sarah_socks).id)

    post wish_purchase_path(@slippers), params: { buyer: @sarah.id }
    delete wish_purchase_path(@slippers), params: { purchase_id: @slippers.purchases.sole.id }
    assert_not @slippers.purchases.exists?
  end

  test "you can't mark it as bought by its owner, or someone in another space" do
    sign_in @admin
    [ @member, users(:outsider) ].each do |buyer|
      post wish_purchase_path(@slippers), params: { buyer: buyer.id }
      assert_response :not_found
    end
    assert_not @slippers.purchases.exists?
  end

  test "the owner still sees nothing" do
    sign_in @admin
    post wish_purchase_path(@slippers), params: { buyer: @sarah.id }
    post wish_purchase_path(@socks), params: { buyer: "name", buyer_name: "Nana" }

    sign_in @member
    [ root_path, wishes_path, shopping_path ].each do |path|
      get path
      assert_no_match(/Bought by|marked|You're getting|Nana/i, Nokogiri::HTML(response.body).at("main").text, path)
    end
  end

  test "deleting whoever marked it keeps the purchase" do
    sign_in @admin
    post wish_purchase_path(@slippers), params: { buyer: @sarah.id }
    @admin.destroy!
    assert_nil @slippers.purchases.sole.recorded_by_id
  end
end
