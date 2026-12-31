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

ActiveRecord::Schema[8.1].define(version: 2026_12_31_130000) do
  create_table "character_bonds", force: :cascade do |t|
    t.integer "character_id", null: false
    t.string "description", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "value", null: false
    t.integer "value_max", null: false
    t.index ["character_id", "position"], name: "index_character_bonds_on_character_id_and_position"
    t.index ["character_id"], name: "index_character_bonds_on_character_id"
  end

  create_table "character_recovery_rolls", force: :cascade do |t|
    t.integer "character_id", null: false
    t.string "condition_kind", null: false
    t.integer "severity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "character_scar_id"
    t.index ["character_id"], name: "index_character_recovery_rolls_on_character_id"
    t.index ["character_scar_id"], name: "index_character_recovery_rolls_on_character_scar_id"
  end

  create_table "character_scars", force: :cascade do |t|
    t.integer "character_id", null: false
    t.string "condition_kind", null: false
    t.string "condition_source", null: false
    t.string "description", null: false
    t.string "stat_gain_stat"
    t.integer "stat_gain_delta"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["character_id"], name: "index_character_scars_on_character_id"
  end

  create_table "character_traits", force: :cascade do |t|
    t.integer "character_id", null: false
    t.string "label", null: false
    t.string "value", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["character_id"], name: "index_character_traits_on_character_id"
  end

  create_table "characters", force: :cascade do |t|
    t.integer "party_id", null: false
    t.string "name", null: false
    t.integer "gold", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "body", default: 10, null: false
    t.integer "body_max", default: 10, null: false
    t.integer "agility", default: 10, null: false
    t.integer "agility_max", default: 10, null: false
    t.integer "control", default: 10, null: false
    t.integer "control_max", default: 10, null: false
    t.integer "stamina", default: 4, null: false
    t.integer "stamina_max", default: 4, null: false
    t.integer "user_id"
    t.integer "body_base", default: 10, null: false
    t.integer "agility_base", default: 10, null: false
    t.integer "control_base", default: 10, null: false
    t.integer "age", null: false
    t.string "physique", null: false
    t.string "skin", null: false
    t.string "hair", null: false
    t.string "face", null: false
    t.string "speech", null: false
    t.string "clothing", null: false
    t.string "virtue", null: false
    t.string "vice", null: false
    t.integer "peak_recovered_wound_severity"
    t.integer "peak_recovered_strain_severity"
    t.integer "peak_recovered_wound_scar_id"
    t.integer "peak_recovered_strain_scar_id"
    t.boolean "deprived", default: false, null: false
    t.text "notes"
    t.string "background", null: false
    t.index ["party_id"], name: "index_characters_on_party_id"
    t.index ["peak_recovered_strain_scar_id"], name: "index_characters_on_peak_recovered_strain_scar_id"
    t.index ["peak_recovered_wound_scar_id"], name: "index_characters_on_peak_recovered_wound_scar_id"
    t.index ["user_id"], name: "index_characters_on_user_id"
  end

  create_table "containers", force: :cascade do |t|
    t.integer "party_id", null: false
    t.string "owner_type", null: false
    t.integer "owner_id", null: false
    t.string "name", null: false
    t.integer "capacity", default: 10, null: false
    t.string "kind", default: "custom", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "party_id, owner_type, owner_id, lower(name)", name: "index_containers_on_owner_and_lower_name", unique: true
    t.index ["owner_type", "owner_id"], name: "index_containers_on_owner"
    t.index ["party_id"], name: "index_containers_on_party_id"
  end

  create_table "item_tags", force: :cascade do |t|
    t.integer "item_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["item_id", "name"], name: "index_item_tags_on_item_id_and_name", unique: true
    t.index ["item_id"], name: "index_item_tags_on_item_id"
  end

  create_table "items", force: :cascade do |t|
    t.integer "party_id", null: false
    t.integer "container_id"
    t.string "name", null: false
    t.integer "slot_position"
    t.boolean "petty", default: false, null: false
    t.datetime "trashed_at"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "bulky", default: false, null: false
    t.string "condition_kind"
    t.integer "condition_value"
    t.integer "die_sides"
    t.integer "uses"
    t.integer "uses_max"
    t.text "description"
    t.string "item_category"
    t.string "condition_source"
    t.boolean "dual_wield", default: false, null: false
    t.integer "trigger_die_sides"
    t.text "trigger_effect"
    t.string "trashed_from_label"
    t.boolean "equipped", default: false, null: false
    t.string "armor_kind"
    t.integer "armor_value"
    t.string "buffer_kind"
    t.integer "buffer_value"
    t.boolean "fatigue", default: false, null: false
    t.integer "recovery_progress", default: 0, null: false
    t.string "body_modifier_kind"
    t.integer "body_modifier_value"
    t.string "agility_modifier_kind"
    t.integer "agility_modifier_value"
    t.string "control_modifier_kind"
    t.integer "control_modifier_value"
    t.integer "cyberware_ctl_cost"
    t.boolean "cyberware_cosmetic", default: false, null: false
    t.index ["container_id", "slot_position"], name: "index_items_on_active_container_slot", unique: true, where: "trashed_at IS NULL AND slot_position IS NOT NULL"
    t.index ["container_id"], name: "index_items_on_container_id"
    t.index ["party_id"], name: "index_items_on_party_id"
  end

  create_table "parties", force: :cascade do |t|
    t.string "name", null: false
    t.integer "gold", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "demo", default: false, null: false
  end

  create_table "party_invites", force: :cascade do |t|
    t.integer "party_id", null: false
    t.integer "created_by_id", null: false
    t.string "token", null: false
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_party_invites_on_created_by_id"
    t.index ["party_id"], name: "index_party_invites_on_active_party", unique: true, where: "revoked_at IS NULL"
    t.index ["party_id"], name: "index_party_invites_on_party_id"
    t.index ["token"], name: "index_party_invites_on_token", unique: true
  end

  create_table "party_memberships", force: :cascade do |t|
    t.integer "party_id", null: false
    t.integer "user_id", null: false
    t.string "role", default: "player", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["party_id", "user_id"], name: "index_party_memberships_on_party_id_and_user_id", unique: true
    t.index ["party_id"], name: "index_party_memberships_on_party_id"
    t.index ["user_id"], name: "index_party_memberships_on_user_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name"
    t.string "theme", default: "system", null: false
    t.boolean "demo", default: false, null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "character_bonds", "characters"
  add_foreign_key "character_recovery_rolls", "character_scars", on_delete: :nullify
  add_foreign_key "character_recovery_rolls", "characters"
  add_foreign_key "character_scars", "characters"
  add_foreign_key "character_traits", "characters"
  add_foreign_key "characters", "character_scars", column: "peak_recovered_strain_scar_id", on_delete: :nullify
  add_foreign_key "characters", "character_scars", column: "peak_recovered_wound_scar_id", on_delete: :nullify
  add_foreign_key "characters", "parties"
  add_foreign_key "characters", "users", on_delete: :nullify
  add_foreign_key "containers", "parties"
  add_foreign_key "item_tags", "items", on_delete: :cascade
  add_foreign_key "items", "containers", on_delete: :nullify
  add_foreign_key "items", "parties"
  add_foreign_key "party_invites", "parties"
  add_foreign_key "party_invites", "users", column: "created_by_id"
  add_foreign_key "party_memberships", "parties"
  add_foreign_key "party_memberships", "users"
  add_foreign_key "sessions", "users"
end
