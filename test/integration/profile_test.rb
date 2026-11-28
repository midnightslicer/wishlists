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
    assert_select "a.person-card[href=?] .person-avatar img[src*='/rails/active_storage/']", person_path(@member)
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

  def profile_params(**user)
    { user: { display_name: @member.display_name }.merge(user) }
  end
end
