class CreateWishesAndPurchases < ActiveRecord::Migration[8.1]
  def change
    # Something on someone's wishlist.
    create_table :wishes do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.integer :price_cents, null: false
      t.string :link
      t.integer :quantity, null: false, default: 1
      # When the owner last changed what they asked for (name, price, link,
      # quantity), so a buyer can see it changed after they bought it.
      t.datetime :changed_at
      # Taken off the list after someone bought it: the owner never sees it
      # again, but the buyer's shopping list still does.
      t.datetime :removed_at
      t.timestamps
    end
    add_index :wishes, [ :user_id, :removed_at ]

    # "I bought this": one row per buyer per wish. Never shown to the
    # wish's owner.
    create_table :purchases do |t|
      t.references :wish, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.integer :quantity, null: false, default: 1
      t.timestamps
    end
    add_index :purchases, [ :wish_id, :user_id ], unique: true
  end
end
