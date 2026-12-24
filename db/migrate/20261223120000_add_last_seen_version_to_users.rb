# The version whose "What's new" each person last closed (AppVersion).
# Everyone here already has been using 1.0, the first one, so there's nothing
# to catch them up on: they hear from the next version.
class AddLastSeenVersionToUsers < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :last_seen_version, :string
    execute "UPDATE users SET last_seen_version = '1.0'"
  end

  def down
    remove_column :users, :last_seen_version
  end
end
