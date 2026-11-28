require "test_helper"

# Each family only ever sees its own space: people, lists, purchases and
# invitations. Anything in another space is a 404, never a 403.
class SpaceIsolationTest < ActionDispatch::IntegrationTest
  setup do
    @outsider = users(:outsider) # The Garcias, an organizer there
    @smith = users(:member)
  end

  test "someone in another space can't see a Smith's list" do
    sign_in @outsider
    get person_path(@smith)
    assert_response :not_found
  end

  test "organizers invite from Everyone; everyone else sees no invite button" do
    sign_in users(:admin) # an organizer of the Smiths
    get root_path
    assert_select ".header-actions a[href=?]", new_space_invitation_path, text: /Invite someone/
    sign_out :user

    sign_in users(:member)
    get root_path
    assert_select "a[href=?]", new_space_invitation_path, count: 0
    get new_space_invitation_path
    assert_response :not_found
  end

  test "the invite page lists who's still to join, and there's no space page" do
    sign_in users(:admin)
    post space_invitations_path, params: { invitation: { email: "abuela@example.com" } }
    get new_space_invitation_path
    assert_select "h2", text: /Waiting to join/
    assert_select "td", text: /abuela@example.com/
    assert_select "nav a[href='/space']", count: 0
    get "/space"
    assert_response :not_found
  end

  test "home and shopping only list your own space" do
    sign_in @outsider
    get root_path
    assert_select ".person-card", 1 # only their own
    assert_no_match(/Member User|Sarah/, response.body)
    get shopping_path
    assert_no_match(/Member User|Sarah/, response.body)
  end

  test "someone in another space can't buy, un-buy or edit a Smith's wish" do
    sign_in @outsider
    post wish_purchase_path(wishes(:slippers))
    assert_response :not_found
    delete wish_purchase_path(wishes(:socks))
    assert_response :not_found
    get edit_wish_path(wishes(:slippers))
    assert_response :not_found
    patch wish_path(wishes(:slippers)), params: { wish: { name: "Mine now" } }
    assert_response :not_found
    delete wish_path(wishes(:slippers))
    assert_response :not_found
    assert_equal "Fuzzy slippers", wishes(:slippers).reload.name
    assert_equal 1, wishes(:socks).purchases.count
  end

  test "you can't edit someone else's wish in your own space either" do
    sign_in users(:sarah)
    patch wish_path(wishes(:slippers)), params: { wish: { name: "Mine now" } }
    assert_response :not_found
  end

  test "an organizer can only see and cancel their own space's invitations" do
    smiths_invite = Invitation.create!(space: spaces(:smiths), email: "cousin@example.com", invited_by: users(:admin))
    sign_in @outsider
    get space_invitation_path(smiths_invite)
    assert_response :not_found
    delete space_invitation_path(smiths_invite)
    assert_response :not_found
    assert Invitation.exists?(smiths_invite.id)
  end

  test "an organizer's invitations go into their own space, whatever the form says" do
    sign_in @outsider
    post space_invitations_path, params: { invitation: { email: "abuela@example.com", space_id: spaces(:smiths).id } }
    assert_equal spaces(:garcias), Invitation.find_by!(email: "abuela@example.com").space
  end

  test "members who aren't organizers can't invite" do
    sign_in @smith
    get new_space_invitation_path
    assert_response :not_found
    post space_invitations_path, params: { invitation: { email: "x@example.com" } }
    assert_response :not_found
    assert_not Invitation.exists?(email: "x@example.com")
  end

  test "your shopping list only has what you bought" do
    sign_in users(:admin)
    get shopping_path
    assert_select ".wish-card", 0
    sign_in users(:sarah)
    get shopping_path
    assert_select wish_card(wishes(:socks))
  end
end
