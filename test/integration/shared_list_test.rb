require "test_helper"

# A list shared by link: anyone can view it, nobody can learn from it what's
# been bought, and the link can't be turned into someone else's.
class SharedListTest < ActionDispatch::IntegrationTest
  setup do
    @member = users(:member) # Sarah bought one of their three pairs of socks
  end

  test "sharing is off until you turn it on from My list" do
    sign_in @member
    get wishes_path
    assert_select ".share-list button", text: /Make a share link/
    assert_nil @member.reload.share_token

    post list_share_path
    assert_redirected_to wishes_path
    token = @member.reload.share_token
    assert_match User::SHARE_TOKEN, token

    follow_redirect!
    assert_select ".share-list input[value=?]", shared_list_url(token)
  end

  test "anyone with the link sees the list, signed out, with nothing about what's been bought" do
    @member.share_list!
    get shared_list_path(@member.share_token)
    assert_response :success
    assert_select "h1", text: "Member User's wishlist"
    assert_select ".wish-card", count: 2
    assert_select ".wish-card", text: /Wool socks/
    assert_select ".wish-card", text: /× 3/
    assert_no_match(/bought|Sarah/i, response.body)
    assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
    assert_equal "no-referrer", response.headers["Referrer-Policy"]
  end

  test "the link holds no id, and the page names no other person or their photo or wreath" do
    @member.share_list!
    path = shared_list_path(@member.share_token)
    assert_equal "/list/#{@member.share_token}", path

    Setting.set("christmas_mode", "true")
    get path
    assert_select "body.christmas"
    assert_select ".profile-avatar[style*='--wreath']", count: 0
    assert_select ".profile-avatar img", count: 0
    assert_no_match(/wreaths|rails\/active_storage|people\//, response.body)
  end

  test "a removed wish isn't shown" do
    @member.share_list!
    wishes(:socks).take_off_list!
    get shared_list_path(@member.share_token)
    assert_select ".wish-card", count: 1
    assert_select ".wish-card", text: /Fuzzy slippers/
  end

  test "a new link cancels the old one, and stopping sharing cancels it too" do
    sign_in @member
    post list_share_path
    old = @member.reload.share_token
    post list_share_path
    new = @member.reload.share_token
    assert_not_equal old, new

    sign_out @member
    get shared_list_path(old)
    assert_response :not_found
    get shared_list_path(new)
    assert_response :success

    sign_in @member
    delete list_share_path
    assert_nil @member.reload.share_token
    sign_out @member
    get shared_list_path(new)
    assert_response :not_found
  end

  test "made-up, malformed or blank-shaped links are a 404" do
    @member.share_list!
    [ "x" * 22, @member.share_token.swapcase, @member.share_token[0..-2], @member.id.to_s ].each do |token|
      get shared_list_path(token)
      assert_response :not_found, token
    end
  end

  test "signed out, you can't turn sharing on or off" do
    post list_share_path
    assert_redirected_to new_user_session_path
    delete list_share_path
    assert_redirected_to new_user_session_path
  end
end
