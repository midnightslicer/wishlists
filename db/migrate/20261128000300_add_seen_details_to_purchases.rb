# What the wish looked like when it was bought, so a buyer can see what
# changed since ("Changed since you bought it" > what changed).
class AddSeenDetailsToPurchases < ActiveRecord::Migration[8.1]
  def up
    change_table :purchases, bulk: true do |t|
      t.string :seen_name
      t.integer :seen_price_cents
      t.string :seen_link
      t.integer :seen_quantity
    end

    # Purchases of wishes unchanged since get today's details. Ones already
    # changed stay blank: what they looked like before is gone.
    execute <<~SQL
      UPDATE purchases SET
        seen_name = (SELECT name FROM wishes WHERE wishes.id = purchases.wish_id),
        seen_price_cents = (SELECT price_cents FROM wishes WHERE wishes.id = purchases.wish_id),
        seen_link = (SELECT link FROM wishes WHERE wishes.id = purchases.wish_id),
        seen_quantity = (SELECT quantity FROM wishes WHERE wishes.id = purchases.wish_id)
      WHERE NOT EXISTS (
        SELECT 1 FROM wishes WHERE wishes.id = purchases.wish_id
          AND wishes.changed_at IS NOT NULL AND wishes.changed_at > purchases.updated_at
      )
    SQL
  end

  def down
    change_table :purchases, bulk: true do |t|
      t.remove :seen_name, :seen_price_cents, :seen_link, :seen_quantity
    end
  end
end
