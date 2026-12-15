require "test_helper"

# The whole point: whoever's list it is never learns what's been bought.
# Every page the owner can reach is checked for any trace of a purchase.
class SurpriseTest < ActionDispatch::IntegrationTest
  setup do
    @owner = users(:member)
    @buyer = users(:sarah)
    @socks = wishes(:socks) # Sarah bought 1 of 3
  end

  test "the owner's own pages show nothing about purchases" do
    purchases(:sarah_socks).update!(progress: :ordered, tracking: "1Z999AA10123456784")
    sign_in @owner
    [ root_path, wishes_path, edit_wish_path(@socks), shopping_path, account_root_path ].each do |path|
      get path
      assert_response :success, path
      assert_no_match(/Bought by|up for grabs|still to get|All bought|You're getting|Already bought|in cart|ordered|arrived|wrapped|tracking|1Z999/i, page_text, path)
      assert_select wish_card(@socks) + " .wish-status", 0, path
    end
  end

  test "the owner's home card doesn't count what's left to buy" do
    sign_in @owner
    get root_path
    assert_select "a.person-card[href=?]", wishes_path, text: /2 wishes/
    assert_select "a.person-card[href=?] .person-stats", wishes_path do |stats|
      assert_no_match(/grabs|bought/i, stats.text)
    end
  end

  test "the owner's list looks the same whether or not anything was bought" do
    sign_in @owner
    get wishes_path
    with_purchase = card_markup(@socks)
    Purchase.delete_all
    get wishes_path
    assert_equal card_markup(@socks), with_purchase
  end

  test "your own list's person page is your own list" do
    sign_in @owner
    get person_path(@owner)
    assert_redirected_to wishes_path
  end

  test "you can't buy from, un-buy on, or move along gifts on your own list" do
    purchases(:sarah_socks).update!(progress: :wrapped, tracking: "1Z999AA10123456784")
    sign_in @owner
    post wish_purchase_path(@socks)
    assert_response :not_found
    patch wish_purchase_path(@socks), params: { progress: "in_cart" }
    assert_response :not_found
    patch wish_purchase_path(@socks), params: { tracking: "" }
    assert_response :not_found
    assert purchases(:sarah_socks).reload.wrapped?
    assert purchases(:sarah_socks).tracking
    delete wish_purchase_path(@socks)
    assert_response :not_found
    assert_equal 1, @socks.purchases.count
  end

  test "taking a bought wish off your list says the same as an unbought one" do
    sign_in @owner
    delete wish_path(@socks)
    bought_flash = flash[:notice].sub(@socks.name, "X")
    delete wish_path(wishes(:slippers))
    assert_equal bought_flash, flash[:notice].sub(wishes(:slippers).name, "X")

    assert Wish.exists?(@socks.id), "kept for Sarah's shopping list"
    assert_not Wish.exists?(wishes(:slippers).id), "nobody bought it, so it's gone"
    get wishes_path
    assert_no_match(/Wool socks/, page_text)
  end

  test "a buyer sees who bought what" do
    sign_in users(:admin)
    get person_path(@owner)
    assert_select "#{wish_card(@socks)} .wish-status", text: /Bought by Sarah/
    assert_select "#{wish_card(@socks)} .wish-status", text: /2 of 3 still to get/
    assert_select ".secret-note", text: /Member User can't see any of this/
  end

  test "WishStatus refuses to be built for the wish's owner" do
    assert_raises(ArgumentError) { WishStatus.new(@socks, viewer: @owner) }
  end

  private

  def page_text
    Nokogiri::HTML(response.body).at("main").text
  end

  def card_markup(wish)
    Nokogiri::HTML(response.body).at_css(wish_card(wish)).to_html
  end
end
