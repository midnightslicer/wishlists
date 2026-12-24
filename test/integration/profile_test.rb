require "test_helper"

class ProfileTest < ActionDispatch::IntegrationTest
  setup do
    @member = users(:member) # color #22c55e, a palette colour
    sign_in @member
  end

  # Regression: the custom box used to post user[color] too, prefilled with
  # the old colour, and as the later field it overrode the chosen swatch.
  test "only the swatches post user[color]; the custom box starts empty" do
    get account_root_path
    assert_response :success
    assert_select "input[name='user[color]']:not([type=radio])", count: 0
    assert_select "input[name='user[color]'][type=radio][checked][value='#22c55e']"
    assert_select "input[name='user[custom_color]']:not([value])"
  end

  test "the app takes its accent from the signed-in person's colour" do
    get account_root_path
    theme = ColorTheme.for("#22c55e")
    assert_select "style#theme-tokens", text: /--accent:#{theme.light["--accent"]}.*prefers-color-scheme: dark.*--accent:#{theme.dark["--accent"]}/
    assert_select "meta[name=theme-color][content='#{theme.surface(:dark)}']"

    @member.update!(color: "#ec4899")
    get account_root_path
    assert_select "style#theme-tokens", text: /--accent:#{ColorTheme.for("#ec4899").light["--accent"]}/
  end

  test "signed-out pages keep the default colours" do
    sign_out @member
    get new_user_session_path
    assert_select "style#theme-tokens", count: 0
  end

  test "a swatch sets the colour, and a custom colour wins over it" do
    { [ "#ec4899", "" ] => "#ec4899", [ "#22c55e", "123ABC" ] => "#123abc" }.each do |(color, custom), expected|
      patch account_profile_path, params: profile_params(color: color, custom_color: custom)
      assert_redirected_to account_root_path
      assert_equal expected, @member.reload.color
    end
  end

  test "a custom colour off the palette is shown in the custom box" do
    @member.update!(color: "#123abc")
    get account_root_path
    assert_select "details.custom-color[open] input[name='user[custom_color]'][value='#123abc']"
    assert_select "input[name='user[color]'][checked]", count: 0
  end

  test "a birthday coming up shows on the person's card" do
    travel_to Date.new(2026, 11, 28) do
      @member.update!(birthday: Date.new(1990, 12, 10))
      sign_in users(:sarah)
      get root_path
      assert_select "a.person-card[href=?] .birthday-hint", person_path(@member), text: "Birthday in 12 days"
    end
  end

  test "uploading a photo shows it on everyone's home page" do
    patch account_profile_path, params: profile_params(avatar: fixture_file_upload("avatar.png", "image/png"))
    assert_redirected_to account_root_path
    assert @member.reload.avatar.attached?

    sign_in users(:sarah)
    get root_path
    assert_select "a.person-card[href=?] .person-avatar img[src='#{photo_path(@member, @member.avatar_version)}']", person_path(@member)
  end

  test "a photo comes straight back, for the browser alone to keep for good; a new one has a new address" do
    attach_avatar
    get photo_path(@member, @member.avatar_version)
    assert_response :success
    assert_equal file_fixture("avatar.png").binread, response.body
    assert_equal "image/png", response.media_type
    assert_equal %w[immutable max-age=31556952 private], response.headers["Cache-Control"].split(", ").sort

    get photo_path(@member, @member.avatar_version), headers: { "If-None-Match" => response.headers["ETag"] }
    assert_response :not_modified

    old = @member.avatar_version
    attach_avatar
    assert_not_equal old, @member.reload.avatar_version
    get photo_path(@member, old)
    assert_response :not_found
    assert_no_match(/max-age=3/, response.headers["Cache-Control"].to_s)
  end

  test "another family can't open a photo, even knowing its address; an admin can" do
    attach_avatar
    sign_in users(:outsider)
    get photo_path(@member, @member.avatar_version)
    assert_response :not_found

    sign_in users(:admin)
    get photo_path(@member, @member.avatar_version)
    assert_response :success
  end

  test "a photo whose file is missing is a 404 nobody keeps" do
    attach_avatar
    @member.avatar.blob.service.delete(@member.avatar.blob.key)
    get photo_path(@member, @member.avatar_version)
    assert_response :not_found
    assert_no_match(/immutable/, response.headers["Cache-Control"].to_s)
  end

  test "a refused photo leaves the page showing initials, not a broken picture" do
    fake = Rack::Test::UploadedFile.new(StringIO.new("<svg/>"), "image/png", original_filename: "x.png")
    patch account_profile_path, params: profile_params(avatar: fake)
    assert_response :unprocessable_content
    assert_select ".person-avatar img", count: 0
  end

  test "a file that isn't a picture is refused, whatever it claims to be" do
    fake = Rack::Test::UploadedFile.new(StringIO.new("<svg onload=alert(1)>"), "image/png", original_filename: "x.png")
    patch account_profile_path, params: profile_params(avatar: fake)
    assert_response :unprocessable_content
    assert_match "Photo must be a JPEG, PNG or WebP image", response.body
    assert_not @member.reload.avatar.attached?
  end

  test "a photo can be removed" do
    @member.avatar.attach(io: file_fixture("avatar.png").open, filename: "avatar.png", content_type: "image/png")
    patch account_profile_path, params: profile_params(remove_avatar: "1")
    assert_not @member.reload.avatar.attached?
  end

  private

  def attach_avatar
    @member.avatar.attach(io: file_fixture("avatar.png").open, filename: "avatar.png", content_type: "image/png")
    @member.reload
  end

  def profile_params(**user)
    { user: { display_name: @member.display_name }.merge(user) }
  end
end
