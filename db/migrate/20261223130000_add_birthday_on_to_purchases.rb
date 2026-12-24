# The birthday a gift could be for, fixed when it's bought (Purchase). Gifts
# bought before this take it from the birthday on file now.
class AddBirthdayOnToPurchases < ActiveRecord::Migration[8.1]
  class User < ActiveRecord::Base
    self.table_name = "users"
  end

  class Wish < ActiveRecord::Base
    self.table_name = "wishes"
    belongs_to :user, class_name: "AddBirthdayOnToPurchases::User"
  end

  class Purchase < ActiveRecord::Base
    self.table_name = "purchases"
    belongs_to :wish, class_name: "AddBirthdayOnToPurchases::Wish"
  end

  def up
    add_column :purchases, :birthday_on, :date
    Purchase.reset_column_information
    Purchase.includes(wish: :user).find_each do |purchase|
      birthday = purchase.wish&.user&.birthday or next
      bought_on = purchase.created_at.to_date
      # February 29 is March 1 in other years, like User#birthday_in.
      in_year = ->(year) { Date.valid_date?(year, birthday.month, birthday.day) ? Date.new(year, birthday.month, birthday.day) : Date.new(year, 3, 1) }
      following = in_year.(bought_on.year)
      following = in_year.(bought_on.year + 1) if following < bought_on
      purchase.update_columns(birthday_on: following)
    end
  end

  def down
    remove_column :purchases, :birthday_on
  end
end
