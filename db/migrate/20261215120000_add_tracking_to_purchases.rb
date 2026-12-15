# A tracking number or link for a gift on its way, for the buyer only.
class AddTrackingToPurchases < ActiveRecord::Migration[8.1]
  def change
    add_column :purchases, :tracking, :string
  end
end
