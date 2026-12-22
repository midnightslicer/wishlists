# http://localhost:3200/rails/mailers/nudge_mailer
class NudgeMailerPreview < ActionMailer::Preview
  def christmas = NudgeMailer.christmas(User.first, Date.new(Date.current.year, 12, 25))
  def birthday = NudgeMailer.birthday(User.first, 60.days.from_now.to_date)
end
