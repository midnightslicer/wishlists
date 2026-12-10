# "Bought" by someone with no account here ("Nana", typed in): the purchase
# has no user, just a name, and recorded_by is whoever typed it. One row per
# name per person who marked it on a wish.
class AddBuyerNameToPurchases < ActiveRecord::Migration[8.1]
  def change
    change_column_null :purchases, :user_id, true
    add_column :purchases, :buyer_name, :string
    add_index :purchases, [ :wish_id, :recorded_by_id, :buyer_name ], unique: true, where: "user_id IS NULL",
                                                                       name: "index_purchases_on_named_buyer"
  end
end
