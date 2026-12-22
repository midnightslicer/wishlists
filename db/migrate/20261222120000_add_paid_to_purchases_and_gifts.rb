# What the buyer actually paid for each one, when they say. Theirs alone.
class AddPaidToPurchasesAndGifts < ActiveRecord::Migration[8.1]
  def change
    add_column :purchases, :paid_cents, :integer
    add_column :gifts, :paid_cents, :integer
  end
end
