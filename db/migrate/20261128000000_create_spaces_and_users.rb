class CreateSpacesAndUsers < ActiveRecord::Migration[8.1]
  def change
    # A space is one family's set of wishlists. Everyone belongs to exactly
    # one, and only ever sees the people and lists in it.
    create_table :spaces do |t|
      t.string :name, null: false
      t.timestamps
    end

    create_table :users do |t|
      t.references :space, null: false, foreign_key: true

      # Devise
      t.string :email, null: false, default: ""
      t.string :encrypted_password, null: false, default: ""
      t.string :reset_password_token
      t.datetime :reset_password_sent_at
      t.datetime :remember_created_at
      t.string :remember_token
      # Rotated to end every session (User#sign_out_everywhere!).
      t.string :session_token

      t.string :display_name, null: false
      t.string :color, null: false, default: "#6366f1"
      t.date :birthday
      # admin: runs the whole server (every space, settings, backups).
      # organizer: invites people into their own space.
      t.boolean :admin, null: false, default: false
      t.boolean :organizer, null: false, default: false

      # Passkeys and two-step verification
      t.string :webauthn_id
      t.text :otp_secret
      t.datetime :otp_enabled_at
      t.integer :otp_last_used_step
      t.text :otp_recovery_codes

      t.timestamps
    end
    add_index :users, :email, unique: true
    add_index :users, :reset_password_token, unique: true
    add_index :users, :webauthn_id, unique: true

    create_table :passkeys do |t|
      t.references :user, null: false, foreign_key: true
      t.string :external_id, null: false
      t.binary :public_key, null: false
      t.integer :algorithm, null: false
      t.integer :sign_count, null: false, default: 0
      t.string :transports
      t.boolean :backed_up, null: false, default: false
      t.string :name, null: false
      t.datetime :last_used_at
      t.timestamps
    end
    add_index :passkeys, :external_id, unique: true

    create_table :invitations do |t|
      t.references :space, null: false, foreign_key: true
      t.references :invited_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :email
      t.string :note
      t.string :token, null: false
      # The person joins as an organizer of the space (can invite others).
      t.boolean :organizer, null: false, default: false
      t.datetime :expires_at, null: false
      t.datetime :accepted_at
      t.timestamps
    end
    add_index :invitations, :token, unique: true
    add_index :invitations, :email

    create_table :settings do |t|
      t.string :key, null: false
      t.text :value
      t.timestamps
    end
    add_index :settings, :key, unique: true
  end
end
