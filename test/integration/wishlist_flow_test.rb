require "test_helper"

class WishlistFlowTest < ActionDispatch::IntegrationTest
  setup do
    @member = users(:member)
    @sarah = users(:sarah)
  end

  test "adding a wish: name and price required, quantity defaults to one" do
    sign_in @sarah
    post wishes_path, params: { wish: { name: "Lego castle", price: "$1,249.50", link: "", quantity: "" } }
    assert_redirected_to wishes_path
    wish = @sarah.wishes.last
    assert_equal [ "Lego castle", 124_950, 1, nil ], [ wish.name, wish.price_cents, wish.quantity, wish.link ]

    follow_redirect!
    assert_select wish_card(wish), text: /\$1,249.50/
  end

  test "a wish without a name or price isn't saved" do
    sign_in @sarah
    assert_no_difference -> { Wish.count } do
      post wishes_path, params: { wish: { name: "", price: "" } }
    end
    assert_response :unprocessable_content
    assert_select ".flash-alert li", text: "Name can't be blank"
    assert_select ".flash-alert li", text: "Price can't be blank"
  end

  test "an unreadable price or link is an error, not a guess" do
    sign_in @sarah
    post wishes_path, params: { wish: { name: "Kite", price: "about twenty", link: "javascript:alert(1)" } }
    assert_response :unprocessable_content
    assert_select ".flash-alert li", text: /Price should be a number/
    assert_select ".flash-alert li", text: /Link must start with http/
  end

  test "changing a wish" do
    sign_in @member
    patch wish_path(wishes(:slippers)), params: { wish: { name: "Fuzzy slippers, size 9", price: "30" } }
    assert_redirected_to wishes_path
    assert_equal [ "Fuzzy slippers, size 9", 3000 ], wishes(:slippers).reload.values_at(:name, :price_cents)
  end

  test "buying, buying more, then never mind" do
    socks = wishes(:socks)
    sign_in users(:admin)
    post wish_purchase_path(socks), headers: { "Referer" => person_url(@member) }
    assert_redirected_to person_url(@member)
    follow_redirect!
    assert_select ".flash-notice", text: /You're getting Wool socks. Member User won't know a thing./
    assert_select "#{wish_card(socks)} .wish-status", text: /You're getting this/
    assert_select "#{wish_card(socks)} .wish-status", text: /Bought by Sarah/
    assert_select "#{wish_card(socks)} .wish-status", text: /1 of 3 still to get/

    post wish_purchase_path(socks), params: { quantity: 1 } # one more: Bought adds to what you have
    assert_equal 2, socks.purchases.find_by(user: users(:admin)).quantity

    get person_path(@member)
    assert_select "#{wish_card(socks)}.is-mine"
    assert_select "#{wish_card(socks)} .wish-status", text: /All 3 bought/

    delete wish_purchase_path(socks)
    assert_not socks.purchases.exists?(user: users(:admin))
    follow_redirect!
    assert_select ".flash-notice", text: /Never mind it is/
  end

  test "you can't buy more than are left" do
    sign_in users(:admin)
    post wish_purchase_path(wishes(:socks)), params: { quantity: 3 } # Sarah has 1 of 3
    assert_equal "Only 2 left to buy for Wool socks.", flash[:alert]
    post wish_purchase_path(wishes(:socks)), params: { quantity: 2 }
    post wish_purchase_path(wishes(:slippers))
    sign_in @sarah
    post wish_purchase_path(wishes(:slippers))
    assert_equal "Someone beat you to it: Fuzzy slippers is all bought.", flash[:alert]
  end

  test "bought wishes move to Already bought" do
    Purchase.create!(wish: wishes(:slippers), user: @sarah)
    sign_in users(:admin)
    get person_path(@member)
    assert_select "h2", text: "Already bought"
    assert_select "#{wish_card(wishes(:slippers))}.is-bought"
  end

  test "a change after you bought it is flagged for you" do
    travel 1.minute do
      wishes(:socks).update!(name: "Wool socks, grey")
    end
    sign_in @sarah
    get person_path(@member)
    assert_select "#{wish_card(wishes(:socks))} .wish-status", text: /Changed since you bought it/
  end

  test "the changed chip opens a popover saying what changed" do
    slippers = wishes(:slippers)
    Purchase.create!(wish: slippers, user: @sarah)
    slippers.update!(name: "Fuzzy slippers, size 9", price: "30", link: "https://shop.example.com/slippers")
    sign_in @sarah
    get person_path(@member)
    card = wish_card(slippers)
    assert_select "#{card} button.changed-chip[popovertarget=?]", "changes_wish_#{slippers.id}"
    assert_select "#{card} #changes_wish_#{slippers.id}[popover]" do
      assert_select "dt", text: "Name"
      assert_select "dd del", text: slippers.name_before_last_save
      assert_select "dd ins", text: "Fuzzy slippers, size 9"
      assert_select "dt", text: "Price"
      assert_select "dd ins", text: "$30"
      assert_select "dt", text: "Link"
      assert_select "dd a[href=?]", "https://shop.example.com/slippers"
      assert_select "dt", text: "How many they want", count: 0
    end
  end

  test "changing a wish back to how it was isn't flagged" do
    slippers = wishes(:slippers)
    Purchase.create!(wish: slippers, user: @sarah)
    name = slippers.name
    slippers.update!(name: "Slippers?")
    slippers.update!(name: name)
    sign_in @sarah
    get person_path(@member)
    assert_select "#{wish_card(slippers)} .changed-chip", count: 0
  end

  test "a bought wish its owner took off stays on the buyer's shopping list until never mind" do
    socks = wishes(:socks)
    socks.take_off_list!
    sign_in @sarah
    get shopping_path
    assert_select "#{wish_card(socks)} .wish-status", text: /Taken off Member User's list/
    assert_select "#{wish_card(socks)} .buy-form", 0
    post wish_purchase_path(socks)
    assert_response :not_found

    delete wish_purchase_path(socks)
    assert_not Wish.exists?(socks.id), "nobody needs it now"
  end

  test "shopping totals what you're getting" do
    sign_in @sarah
    post wish_purchase_path(wishes(:slippers))
    get shopping_path
    assert_select ".page-header p", text: /2 gifts for 1 person, about \$36.99 in all/
  end

  test "the shopping page links straight to everyone else's list" do
    sign_in @sarah
    get shopping_path
    assert_select ".shop-list-chip[href=?]", person_path(@member), text: /Member/
    assert_select ".shop-list-chip[href=?]", person_path(users(:admin))
    assert_select ".shop-list-chip[href=?]", person_path(@sarah), count: 0
    assert_select ".shop-list-chip[href=?]", person_path(users(:outsider)), count: 0
  end

  test "dragging My list into order: saved for the owner, and buyers see it that way" do
    sign_in @member
    get wishes_path
    assert_select ".wish-list[data-controller=sortable][data-sortable-url-value=?]", order_wishes_path
    assert_select ".sort-handle", 2

    patch order_wishes_path, params: { ids: [ wishes(:socks).id, wishes(:slippers).id ] }
    assert_response :no_content
    get wishes_path
    assert_select ".wish-card:first-child .wish-name", text: "Wool socks"
    sign_out :user

    sign_in @sarah
    get person_path(@member)
    assert_select ".wish-card:first-child .wish-name", text: "Wool socks" # the open list, in the owner's order
    patch order_wishes_path, params: { ids: [ wishes(:slippers).id, wishes(:socks).id ] }
    assert_equal [ wishes(:socks), wishes(:slippers) ], @member.reload.listed_wishes.to_a, "you can only reorder your own list"
  end

  test "pages need sign-in" do
    [ root_path, wishes_path, person_path(@member), shopping_path ].each do |path|
      get path
      assert_redirected_to new_user_session_path, path
    end
  end

  test "wish names are escaped" do
    sign_in @sarah
    post wishes_path, params: { wish: { name: "<img src=x onerror=alert(1)>", price: "1" } }
    follow_redirect!
    assert_no_match(/<img src=x/, response.body)
    assert_match(/&lt;img src=x/, response.body)
  end

  test "links out open in a new tab without a referrer; same-site requests keep theirs" do
    sign_in @sarah
    get person_path(@member)
    assert_select "a.wish-link[href='https://www.example.com/slippers'][target=_blank][rel~=noreferrer]", text: /example.com/
    assert_select "meta[name=referrer][content=same-origin]"
  end
end
