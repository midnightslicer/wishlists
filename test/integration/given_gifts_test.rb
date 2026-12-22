require "test_helper"

# "Given" on Shopping, "Got it" on My list, and the two archives.
class GivenGiftsTest < ActionDispatch::IntegrationTest
  setup do
    @member, @sarah, @admin = users(:member), users(:sarah), users(:admin)
    @socks, @slippers = wishes(:socks), wishes(:slippers)
  end

  test "Given asks first, then moves the gift to both archives" do
    Purchase.create!(wish: @slippers, user: @sarah)
    sign_in @sarah
    get shopping_path
    assert_select "#{wish_card(@slippers)} .give-popover", text: /removed from Member User's wishlist.*Member User will see it.*can't be undone/m
    assert_select "#{wish_card(@socks)} .give-popover", text: /1 of the 3 they wanted comes off/

    post give_wish_purchase_path(@slippers)
    assert_redirected_to shopping_path
    follow_redirect!
    assert_select wish_card(@slippers), 0
    assert_select ".gift-archive", text: /Fuzzy slippers.*Given to Member User/m

    sign_in @member
    get wishes_path
    assert_select wish_card(@slippers), 0
    assert_select ".gift-archive", text: /Fuzzy slippers.*From Sarah/m
  end

  test "nobody else sees either archive" do
    Gift.give!(purchases(:sarah_socks))
    @member.share_list!
    sign_in @admin
    [ root_path, person_path(@member), person_path(@sarah), shopping_path, wishes_path, shared_list_path(@member.share_token) ].each do |path|
      get path
      assert_response :success
      assert_select ".gift-archive", 0, path
      assert_no_match(/From Sarah|Given to/, response.body, path)
    end
    sign_in @sarah # the giver doesn't see the receiver's archive, either
    get person_path(@member)
    assert_select ".gift-archive", 0
  end

  test "only your own purchase can be given" do
    [ @admin, @member, users(:outsider) ].each do |user|
      sign_in user
      post give_wish_purchase_path(@socks)
      assert_response :not_found
    end
    assert_equal 0, Gift.count
  end

  test "Got it, with a typed name, from someone in the space, or blank" do
    sign_in @member
    post wish_received_gift_path(@socks), params: { giver: "name", giver_name: " Aunt  Jo ", quantity: 1 }
    post wish_received_gift_path(@socks), params: { giver: @admin.id, quantity: 1 }
    post wish_received_gift_path(@slippers), params: { giver: "" }
    follow_redirect!
    assert_equal [ "Aunt Jo", "Admin User", nil ], Gift.order(:id).map(&:giver_display_name)
    assert_equal 1, @socks.reload.quantity
    assert_select ".gift-archive .wish-card", 3
    assert_select ".gift-archive", text: /From Aunt Jo/

    sign_in @admin # they never said they bought it, so it's not in theirs
    get shopping_path
    assert_select ".gift-archive", 0
  end

  test "Put it back, only on ones you wrote down yourself" do
    given = Gift.give!(purchases(:sarah_socks))
    got = Gift.receive!(@slippers)
    sign_in @sarah
    delete received_gift_path(got)
    assert_response :not_found
    sign_in @member
    get wishes_path
    assert_select ".gift-archive form[action=?]", received_gift_path(got), 1
    assert_select ".gift-archive form[action=?]", received_gift_path(given), 0
    delete received_gift_path(given)
    assert_response :not_found
    delete received_gift_path(got)
    follow_redirect!
    assert_select ".wish-layout .wish-list h3", text: "Fuzzy slippers"
    assert_not Gift.exists?(got.id)
  end

  test "Got it refuses other people's wishes, strangers, and silly numbers" do
    sign_in @member
    post wish_received_gift_path(wishes(:olivias_book))
    assert_response :not_found
    post wish_received_gift_path(@socks), params: { giver: users(:outsider).id }
    assert_response :not_found
    [ { quantity: 4 }, { quantity: 0 }, { giver: "name", giver_name: " " }, { giver: "name", giver_name: "x" * 61 } ].each do |params|
      post wish_received_gift_path(@socks), params: params
      assert flash[:alert].present?, params.inspect
    end
    sign_in @sarah
    post wish_received_gift_path(@socks)
    assert_response :not_found
    assert_equal 0, Gift.count
  end

  test "Got it says and shows the same whether or not they'd bought it" do
    pages = [ true, false ].map do |bought|
      Gift.delete_all
      wish = @member.wishes.create!(name: "Kite", price: "20")
      Purchase.create!(wish:, user: @sarah) if bought
      sign_in @member
      post wish_received_gift_path(wish), params: { giver: @sarah.id }
      follow_redirect!
      Nokogiri::HTML(response.body).at("main").text.squish + flash[:notice].to_s
    end
    assert_equal pages.first, pages.last
  end

  test "got without saying who: the buyer still has it, and the owner isn't told" do
    Purchase.create!(wish: @slippers, user: @sarah)
    sign_in @member
    post wish_received_gift_path(@slippers), params: { giver: "" }
    follow_redirect!
    assert_no_match(/Sarah/, css_select(".gift-archive").text)
    sign_in @sarah
    get shopping_path
    assert_select wish_card(@slippers), 1
  end

  test "Shopping says when a gift will be marked given on its own" do
    purchases(:sarah_socks).update_columns(created_at: Time.utc(2026, 12, 1))
    sign_in @sarah
    get shopping_path
    assert_select ".given-line", 0 # still in the cart
    patch wish_purchase_path(@socks), params: { progress: "ordered" }
    get shopping_path
    assert_select "#{wish_card(@socks)} .given-line", text: /January 31, and Member User will see it then/
  end
end
