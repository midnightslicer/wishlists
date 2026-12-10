# "Nana bought this": someone can mark a gift as bought by another person in
# the space (who isn't using the app). The purchase is the buyer's, so it
# counts on their shopping list, not on the one who marked it; recorded_by
# is who marked it, so they can still say "Never mind".
class AddRecordedByToPurchases < ActiveRecord::Migration[8.1]
  def change
    add_reference :purchases, :recorded_by, foreign_key: { to_table: :users, on_delete: :nullify }
  end
end
