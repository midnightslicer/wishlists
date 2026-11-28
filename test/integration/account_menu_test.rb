require "test_helper"

class AccountMenuTest < ActionDispatch::IntegrationTest
  test "the avatar menu holds the account and sign-out links, plus Admin for admins" do
    sign_in users(:member)
    get root_path
    assert_select ".user-menu .user-menu-header", text: /Member User.*The Smiths/m
    assert_select ".user-menu a[href=?]", account_root_path
    assert_select ".user-menu form[action=?]", destroy_user_session_path
    assert_select "a[href=?]", admin_root_path, count: 0

    sign_out users(:member)
    sign_in users(:admin)
    get root_path
    assert_select ".user-menu a[href=?]", admin_root_path
    assert_select ".nav-links a[href=?]", admin_root_path, count: 0
  end

  test "the main pages are in the top nav and, for phones, the tab bar, with the current one marked" do
    sign_in users(:member)
    get wishes_path
    assert_select ".nav-links a", count: 2 # Everyone is the brand up there
    assert_select ".tab-bar[data-controller=tab-bar] .tab-bar-link", count: 3
    assert_select ".tab-bar a[href=?]", root_path, text: "Everyone"
    assert_select ".tab-bar a[aria-current=page]", count: 1, text: "My list"

    sign_out users(:member)
    get new_user_session_path
    assert_select ".tab-bar", count: 0
  end
end
