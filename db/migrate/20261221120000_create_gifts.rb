# The archive: gifts that have been given. A copy of the wish as it was, so
# it outlives the wish and its purchase, and so the owner's archive never has
# to look at purchases.
class CreateGifts < ActiveRecord::Migration[8.1]
  def change
    create_table :gifts do |t|
      t.references :user, null: false, foreign_key: true
      t.references :giver, foreign_key: { to_table: :users }
      t.string :giver_name
      t.references :wish, foreign_key: true
      t.string :name, null: false
      t.integer :price_cents, null: false
      t.string :link
      t.integer :quantity, null: false, default: 1
      t.date :given_on, null: false
      t.boolean :bought, null: false, default: false
      t.timestamps
      # The receiver wrote it down ("Got it"), so they can put it back; and
      # the buyer's purchase it used up, to bring back if they do.
      t.boolean :received, null: false, default: false
      t.json :used_purchase
    end
  end
end
