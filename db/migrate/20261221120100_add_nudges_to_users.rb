# When each person was last emailed to update their list, so a nudge goes
# out once per Christmas and once per birthday.
class AddNudgesToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :christmas_nudged_on, :date
    add_column :users, :birthday_nudged_on, :date
  end
end
