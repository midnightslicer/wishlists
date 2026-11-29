# A secret for each person's public, view-only list (SharedListsController):
# nil until they turn sharing on; a new one cancels the old link.
class AddShareTokenToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :share_token, :string
    add_index :users, :share_token, unique: true
  end
end
