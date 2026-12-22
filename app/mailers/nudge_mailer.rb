# "Christmas is coming, is your list up to date?" (NudgeWishlistsJob). Only
# about their own list as they see it: never anything about purchases.
class NudgeMailer < ApplicationMailer
  def christmas(user, date)
    nudge(user, date, "Christmas is coming: is your wishlist ready?")
  end

  def birthday(user, date)
    nudge(user, date, "Your birthday is coming: is your wishlist ready?")
  end

  private

  def nudge(user, date, subject)
    @user = user
    @date = date
    @count = user.listed_wishes.count
    mail(to: user.email, subject:)
  end
end
