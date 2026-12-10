require "test_helper"

# The admin screens are plain index/edit pages with no model logic of their
# own, so they regress silently. These assert they render, and that admins
# manage spaces without seeing anyone's lists.
class AdminPagesTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:admin)
    sign_in @admin
  end

  test "invitations are listed newest first, with their status" do
    old = Invitation.create!(email: "old@example.com", space: spaces(:smiths), invited_by: @admin)
    old.update_column(:created_at, 2.days.ago)
    recent = Invitation.create!(email: "recent@example.com", space: spaces(:garcias), invited_by: @admin)

    get admin_invitations_path
    assert_response :success
    assert_equal [ recent.email, old.email ], css_select("tbody tr td:first-child").map { |td| td.text.strip }
    assert_select ".status-chip", text: "pending", count: 2
  end

  test "christmas mode is the admin's switch, and puts snow, lights and the rest on everyone's pages" do
    get wishes_path
    assert_select "#snow", count: 0
    assert_select "body.christmas", count: 0
    assert_select ".person-avatar[style*='--wreath']", count: 0
    assert_select ".xmas-lights", count: 0

    patch admin_settings_path, params: { settings: { christmas_mode: "1" } }
    assert AppSettings.christmas_mode?
    get admin_settings_path
    assert_select "input[type=checkbox][name='settings[christmas_mode]'][checked]"

    sign_out @admin
    sign_in users(:member)
    get wishes_path
    assert_select "#snow[data-controller=snow][data-turbo-permanent]"
    assert_select "body.christmas[data-signed-in]"
    assert_select "nav .xmas-lights span", count: 96
    wreath = wreath_path(Wreath::VERSION, users(:member).id, format: :svg)
    assert_select ".nav-avatar[style*=?]", %(--wreath: url("#{wreath}"))
    get wreath
    assert_response :success
    assert_equal "image/svg+xml", response.media_type
    assert_includes response.headers["Cache-Control"], "immutable"
    assert_equal Wreath.new(users(:member).id).to_svg, response.body
    patch admin_settings_path, params: { settings: { christmas_mode: "0" } }
    assert AppSettings.christmas_mode?, "only an admin can switch it"

    sign_out users(:member)
    sign_in @admin
    patch admin_settings_path, params: { settings: { christmas_mode: "0" } }
    assert_not AppSettings.christmas_mode?
    get wishes_path
    assert_select "#snow", count: 0
  end

  test "wreaths are for signed-in people, and only the current drawing" do
    get wreath_path(Wreath::VERSION + 1, 1, format: :svg)
    assert_response :not_found
    sign_out @admin
    get wreath_path(Wreath::VERSION, 1, format: :svg)
    assert_response :unauthorized
  end

  test "spaces, settings, people, backup and account pages render" do
    [ admin_spaces_path, edit_admin_space_path(spaces(:garcias)), admin_settings_path, admin_users_path,
      new_admin_invitation_path, admin_backup_path, account_root_path ].each do |path|
      get path
      assert_response :success, "#{path} returned #{response.status}"
    end
  end

  test "making a space leads to inviting its first person as an organizer" do
    post admin_spaces_path, params: { space: { name: "The Parks" } }
    space = Space.find_by!(name: "The Parks")
    assert_redirected_to new_admin_invitation_path(space_id: space.id, organizer: 1)
    follow_redirect!
    assert_select "select[name='invitation[space_id]'] option[selected][value=?]", space.id.to_s
    assert_select "input[type=checkbox][name='invitation[organizer]'][checked]"

    post admin_invitations_path, params: { invitation: { email: "", space_id: space.id, organizer: "1" } }
    assert Invitation.find_by!(space: space).organizer?
  end

  test "an admin sees who's in a space, never their lists or purchases" do
    get edit_admin_space_path(spaces(:smiths))
    assert_select "td", text: "Member User"
    assert_no_match(/Wool socks|Fuzzy slippers|Bought/, response.body)
  end

  test "an admin can't open another space's lists" do
    get person_path(users(:outsider))
    assert_response :not_found
  end

  test "deleting a space takes its accounts and lists, but not your own space" do
    delete admin_space_path(spaces(:smiths))
    assert Space.exists?(spaces(:smiths).id)

    outsider, book = users(:outsider).id, wishes(:olivias_book).id
    delete admin_space_path(spaces(:garcias))
    assert_not Space.exists?(name: "The Garcias")
    assert_not User.exists?(outsider)
    assert_not Wish.exists?(book)
  end

  test "deleting an account takes its list and what it bought" do
    purchase, socks = purchases(:sarah_socks).id, wishes(:socks).id
    delete admin_user_path(users(:sarah))
    assert_not Purchase.exists?(purchase)
    delete admin_user_path(users(:member))
    assert_not Wish.exists?(socks)
  end

  test "admins make and unmake organizers" do
    patch admin_user_path(users(:member)), params: { user: { organizer: "1" } }
    assert users(:member).reload.organizer?
    assert_not users(:member).admin?
  end

  test "members can't reach the admin area" do
    sign_in users(:member)
    [ admin_users_path, admin_settings_path, admin_spaces_path, admin_invitations_path, admin_backup_path ].each do |path|
      get path
      assert_response :forbidden, path
    end
  end

  test "invitation emails name the space and the link" do
    invitation = Invitation.create!(email: "sam@example.com", space: spaces(:garcias), invited_by: @admin)
    mail = HearthAuth::InvitationMailer.invite(invitation, "https://wishlists.example.com/invitations/abc")
    assert_equal "Join The Garcias on Wishlists", mail.subject
    assert_includes mail.text_part.body.to_s, "https://wishlists.example.com/invitations/abc"
    assert_includes mail.html_part.body.to_s, "The Garcias"
  end
end
