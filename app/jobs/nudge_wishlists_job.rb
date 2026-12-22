# Daily (config/recurring.yml): emails people 60 days before Christmas, and
# 60 days before their own birthday, to freshen up their list. Never says a
# word about what's been bought.
class NudgeWishlistsJob < ApplicationJob
  DAYS_BEFORE = 60
  # If the server was off (or email broken) on the day, it still goes out
  # within the week. Later than that, or for someone new, it's skipped.
  LATE_BY = 6

  def perform(today = Date.current)
    return unless HearthAuth.config.email_enabled.call # try again tomorrow

    christmas = Date.new(today.year, 12, 25)
    User.find_each do |user|
      nudge(user, :christmas, christmas, today)
      nudge(user, :birthday, user.next_birthday(today), today) if user.birthday
    end
  end

  private

  def nudge(user, occasion, date, today)
    return unless (date - today).to_i.between?(DAYS_BEFORE - LATE_BY, DAYS_BEFORE)

    last = user.public_send(:"#{occasion}_nudged_on")
    return if last && last > today - DAYS_BEFORE

    NudgeMailer.public_send(occasion, user, date).deliver_later
    user.update_column(:"#{occasion}_nudged_on", today)
  end
end
