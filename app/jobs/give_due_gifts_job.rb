# Daily (config/recurring.yml): marks gifts given for buyers who didn't,
# about a month after the day they were for (Purchase#gives_itself_on).
# Anything missed while the server was off is caught on the next run.
class GiveDueGiftsJob < ApplicationJob
  def perform(today = Date.current)
    Purchase.includes(wish: :user).find_each do |purchase|
      next unless purchase.gives_itself_on&.<=(today)

      Gift.give!(purchase, on: purchase.occasion)
    rescue ActiveRecord::ActiveRecordError => error
      Rails.error.report(error, handled: true) # one bad row shouldn't hold up the rest
    end
  end
end
