# Owners drag their list into the order they like; buyers see it that way.
class AddPositionToWishes < ActiveRecord::Migration[8.1]
  def up
    add_column :wishes, :position, :integer, null: false, default: 0
    # Today's order (oldest first) becomes the starting order.
    execute <<~SQL
      UPDATE wishes SET position = (
        SELECT COUNT(*) FROM wishes AS earlier
        WHERE earlier.user_id = wishes.user_id
          AND (earlier.created_at < wishes.created_at OR (earlier.created_at = wishes.created_at AND earlier.id < wishes.id))
      )
    SQL
  end

  def down
    remove_column :wishes, :position
  end
end
