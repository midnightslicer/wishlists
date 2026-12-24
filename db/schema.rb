# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_23_130000) do
  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "gifts", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "giver_id"
    t.string "giver_name"
    t.integer "wish_id"
    t.string "name", null: false
    t.integer "price_cents", null: false
    t.string "link"
    t.integer "quantity", default: 1, null: false
    t.date "given_on", null: false
    t.boolean "bought", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "received", default: false, null: false
    t.json "used_purchase"
    t.integer "paid_cents"
    t.index ["giver_id"], name: "index_gifts_on_giver_id"
    t.index ["user_id"], name: "index_gifts_on_user_id"
    t.index ["wish_id"], name: "index_gifts_on_wish_id"
  end

  create_table "invitations", force: :cascade do |t|
    t.integer "space_id", null: false
    t.integer "invited_by_id"
    t.string "email"
    t.string "note"
    t.string "token", null: false
    t.boolean "organizer", default: false, null: false
    t.datetime "expires_at", null: false
    t.datetime "accepted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_invitations_on_email"
    t.index ["invited_by_id"], name: "index_invitations_on_invited_by_id"
    t.index ["space_id"], name: "index_invitations_on_space_id"
    t.index ["token"], name: "index_invitations_on_token", unique: true
  end

  create_table "passkeys", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "external_id", null: false
    t.binary "public_key", null: false
    t.integer "algorithm", null: false
    t.integer "sign_count", default: 0, null: false
    t.string "transports"
    t.boolean "backed_up", default: false, null: false
    t.string "name", null: false
    t.datetime "last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["external_id"], name: "index_passkeys_on_external_id", unique: true
    t.index ["user_id"], name: "index_passkeys_on_user_id"
  end

  create_table "purchases", force: :cascade do |t|
    t.integer "wish_id", null: false
    t.integer "user_id"
    t.integer "quantity", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "seen_name"
    t.integer "seen_price_cents"
    t.string "seen_link"
    t.integer "seen_quantity"
    t.integer "recorded_by_id"
    t.string "buyer_name"
    t.integer "progress", default: 0, null: false
    t.string "tracking"
    t.integer "paid_cents"
    t.date "birthday_on"
    t.index ["recorded_by_id"], name: "index_purchases_on_recorded_by_id"
    t.index ["user_id"], name: "index_purchases_on_user_id"
    t.index ["wish_id", "recorded_by_id", "buyer_name"], name: "index_purchases_on_named_buyer", unique: true, where: "user_id IS NULL"
    t.index ["wish_id", "user_id"], name: "index_purchases_on_wish_id_and_user_id", unique: true
    t.index ["wish_id"], name: "index_purchases_on_wish_id"
  end

  create_table "settings", force: :cascade do |t|
    t.string "key", null: false
    t.text "value"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_settings_on_key", unique: true
  end

  create_table "sign_in_links", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "token_digest", null: false
    t.string "code_digest"
    t.integer "code_attempts", default: 0, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token_digest"], name: "index_sign_in_links_on_token_digest", unique: true
    t.index ["user_id"], name: "index_sign_in_links_on_user_id"
  end

  create_table "spaces", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "users", force: :cascade do |t|
    t.integer "space_id", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.string "remember_token"
    t.string "session_token"
    t.string "display_name", null: false
    t.string "color", default: "#6366f1", null: false
    t.date "birthday"
    t.boolean "admin", default: false, null: false
    t.boolean "organizer", default: false, null: false
    t.string "webauthn_id"
    t.text "otp_secret"
    t.datetime "otp_enabled_at"
    t.integer "otp_last_used_step"
    t.text "otp_recovery_codes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "share_token"
    t.date "christmas_nudged_on"
    t.date "birthday_nudged_on"
    t.string "last_seen_version"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["share_token"], name: "index_users_on_share_token", unique: true
    t.index ["space_id"], name: "index_users_on_space_id"
    t.index ["webauthn_id"], name: "index_users_on_webauthn_id", unique: true
  end

  create_table "wishes", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "name", null: false
    t.integer "price_cents", null: false
    t.string "link"
    t.integer "quantity", default: 1, null: false
    t.datetime "changed_at"
    t.datetime "removed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "position", default: 0, null: false
    t.index ["user_id", "removed_at"], name: "index_wishes_on_user_id_and_removed_at"
    t.index ["user_id"], name: "index_wishes_on_user_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "gifts", "users"
  add_foreign_key "gifts", "users", column: "giver_id"
  add_foreign_key "gifts", "wishes"
  add_foreign_key "invitations", "spaces"
  add_foreign_key "invitations", "users", column: "invited_by_id", on_delete: :nullify
  add_foreign_key "passkeys", "users"
  add_foreign_key "purchases", "users"
  add_foreign_key "purchases", "users", column: "recorded_by_id", on_delete: :nullify
  add_foreign_key "purchases", "wishes"
  add_foreign_key "sign_in_links", "users"
  add_foreign_key "users", "spaces"
  add_foreign_key "wishes", "users"
end
