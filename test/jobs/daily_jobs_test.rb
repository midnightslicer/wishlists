require "test_helper"
require "fugit" # reads schedules, for Solid Queue

class DailyJobsTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  setup do
    @member = users(:member)
    Setting.set("smtp_host", "smtp.example.com")
  end

  teardown { Current.reset }

  test "gives what's due, dated the day it was for, and leaves the rest" do
    purchases(:sarah_socks).update_columns(created_at: Time.utc(2026, 11, 20), progress: :wrapped)
    in_cart = Purchase.create!(wish: wishes(:slippers), user: users(:sarah), created_at: Time.utc(2026, 11, 20))
    GiveDueGiftsJob.perform_now(Date.new(2027, 1, 30))
    assert_equal 0, Gift.count
    GiveDueGiftsJob.perform_now(Date.new(2027, 2, 3)) # a few days late still works
    gift = Gift.sole
    assert_equal [ @member, users(:sarah), Date.new(2026, 12, 25) ], [ gift.user, gift.giver, gift.given_on ]
    assert_not Purchase.exists?(purchases(:sarah_socks).id)
    assert Purchase.exists?(in_cart.id)
  end

  test "Christmas: everyone, once, 60 days before" do
    assert_no_enqueued_emails { NudgeWishlistsJob.perform_now(Date.new(2026, 10, 25)) }
    assert_enqueued_emails(User.count) { NudgeWishlistsJob.perform_now(Date.new(2026, 10, 26)) }
    assert_no_enqueued_emails { NudgeWishlistsJob.perform_now(Date.new(2026, 10, 27)) }
    assert_enqueued_emails(User.count) { NudgeWishlistsJob.perform_now(Date.new(2027, 10, 26)) }
  end

  test "birthday: only them, once, 60 days before" do
    @member.update!(birthday: "1990-06-30")
    assert_no_enqueued_emails { NudgeWishlistsJob.perform_now(Date.new(2026, 4, 30)) }
    assert_enqueued_emails(1) { NudgeWishlistsJob.perform_now(Date.new(2026, 5, 1)) }
    assert_no_enqueued_emails { NudgeWishlistsJob.perform_now(Date.new(2026, 5, 2)) }
  end

  test "a birthday early in the year is nudged the year before" do
    @member.update!(birthday: "1990-01-15")
    assert_enqueued_emails(1) { NudgeWishlistsJob.perform_now(Date.new(2026, 11, 16)) }
  end

  test "a missed day still goes out within the week, not later" do
    assert_no_enqueued_emails { NudgeWishlistsJob.perform_now(Date.new(2026, 11, 2)) }
    assert_enqueued_emails(User.count) { NudgeWishlistsJob.perform_now(Date.new(2026, 11, 1)) }
  end

  test "nothing's sent, or counted as sent, while email isn't set up" do
    Setting.set("smtp_host", "")
    assert_no_enqueued_emails { NudgeWishlistsJob.perform_now(Date.new(2026, 10, 26)) }
    assert_nil @member.reload.christmas_nudged_on
  end

  test "the email is about their own list and says nothing of purchases" do
    Setting.set("app_url", "https://wishlists.example.com")
    { christmas: /Christmas is coming/, birthday: /Your birthday is coming/ }.each do |occasion, subject|
      mail = NudgeMailer.public_send(occasion, @member, Date.new(2026, 12, 25))
      assert_equal [ @member.email ], mail.to
      assert_match subject, mail.subject
      [ mail.html_part, mail.text_part ].each do |part|
        text = part.body.decoded
        assert_match(/2 wishes/, text)
        assert_match "https://wishlists.example.com/wishes", text
        assert_no_match(/bought|sarah|grabs/i, text)
      end
    end
  end

  test "the schedule names jobs that exist" do
    tasks = Rails.application.config_for(:recurring, env: "production")
    assert_equal [ GiveDueGiftsJob, NudgeWishlistsJob ], tasks.values.filter_map { |task| task[:class]&.constantize }
    tasks.each_value { |task| assert Fugit.parse(task[:schedule]), task[:schedule] }
  end
end
