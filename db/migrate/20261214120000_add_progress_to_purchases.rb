# How far along a gift is, for whoever's getting it: bought (just marked),
# ordered, arrived, wrapped.
class AddProgressToPurchases < ActiveRecord::Migration[8.1]
  def change
    add_column :purchases, :progress, :integer, default: 0, null: false
  end
end
