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

  # The strongest way to say it: what isn't read can't be given away, by the
  # page or by how long it takes.
  test "the owner's own pages never look at purchases, or at when a wish was last touched" do
    @owner.share_list!
    sign_in @owner
    [ wishes_path, edit_wish_path(@socks), new_wish_path, account_root_path, shared_list_path(@owner.share_token) ].each do |path|
      queries = capture_sql { get path }
      assert_response :success, path
      assert_empty queries.grep(/purchases/), path
    end
  end

  test "a purchase changes nothing in the owner's responses, headers included" do
    @owner.share_list!
    sign_in @owner
    paths = [ root_path, wishes_path, edit_wish_path(@socks), account_root_path, shared_list_path(@owner.share_token) ]
    before = paths.map { |path| owner_sees(path) }

    sign_in @buyer
    post wish_purchase_path(@socks), params: { quantity: 2 }
    patch wish_purchase_path(@socks), params: { progress: "wrapped" }
    get shopping_path # the buyer's own message, in the browser this test shares
    sign_in @owner
    paths.zip(before).each { |path, was| assert_equal was, owner_sees(path), path }
  end

  test "an admin's backup page counts the same after taking off a wish, bought or not" do
    @owner.update!(admin: true)
    sign_in @owner
    [ [ @socks, 2 ], [ wishes(:slippers), 1 ] ].each do |wish, left|
      delete wish_path(wish)
      get admin_backup_path
      assert_match(/\b#{left} wish(es)?\b/, page_text)
    end
  end

  test "counts for shoppers leave the viewer out altogether" do
    counts = @owner.space.list_counts(viewer: @owner)
    assert_not counts.key?(@owner.id)
    seen_by_sarah = @owner.space.list_counts(viewer: @buyer)
    assert_equal Space::ListCount.new(wishes: 2, open: 2), seen_by_sarah.fetch(@owner.id)
    assert_equal Space::ListCount.new(wishes: 0, open: 0), seen_by_sarah.fetch(users(:admin).id)

    purchases(:sarah_socks).update!(quantity: 3)
    wishes(:slippers).take_off_list!
    assert_equal Space::ListCount.new(wishes: 1, open: 0), @owner.space.list_counts(viewer: @buyer).fetch(@owner.id)
  end

  test "what's new says nothing about anyone's gifts, to anyone" do
    sign_in @owner
    get account_root_path
    owner = css_select("#changelog").to_html
    sign_in @buyer
    get account_root_path
    assert_equal css_select("#changelog").to_html, owner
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

  # The page and its headers (its ETag and length too), without what's
  # different on every request.
  def owner_sees(path)
    get path
    assert_response :success, path
    page = Nokogiri::HTML(response.body)
    page.css("meta[name=csrf-token], input[name=authenticity_token]").each(&:remove)
    [ page.to_html, response.headers.to_h.except("x-request-id", "x-runtime", "set-cookie") ]
  end

  def page_text
    Nokogiri::HTML(response.body).at("main").text
  end

  def card_markup(wish)
    Nokogiri::HTML(response.body).at_css(wish_card(wish)).to_html
  end
end
