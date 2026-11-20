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

ActiveRecord::Schema[8.1].define(version: 2026_11_20_154641) do
  create_table "characters", force: :cascade do |t|
    t.integer "party_id", null: false
    t.string "name", null: false
    t.integer "gold", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "strength", default: 10, null: false
    t.integer "strength_max", default: 10, null: false
    t.integer "dexterity", default: 10, null: false
    t.integer "dexterity_max", default: 10, null: false
    t.integer "willpower", default: 10, null: false
    t.integer "willpower_max", default: 10, null: false
    t.integer "hp", default: 4, null: false
    t.integer "hp_max", default: 4, null: false
    t.index ["party_id"], name: "index_characters_on_party_id"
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
    t.index ["owner_type", "owner_id"], name: "index_containers_on_owner"
    t.index ["party_id"], name: "index_containers_on_party_id"
  end

  create_table "items", force: :cascade do |t|
    t.integer "party_id", null: false
    t.integer "container_id", null: false
    t.string "name", null: false
    t.integer "slot_position"
    t.boolean "petty", default: false, null: false
    t.datetime "trashed_at"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "bulky", default: false, null: false
    t.boolean "fatigue", default: false, null: false
    t.index ["container_id", "slot_position"], name: "index_items_on_active_container_slot", unique: true, where: "trashed_at IS NULL AND slot_position IS NOT NULL"
    t.index ["container_id"], name: "index_items_on_container_id"
    t.index ["party_id"], name: "index_items_on_party_id"
  end

  create_table "parties", force: :cascade do |t|
    t.string "name", null: false
    t.integer "gold", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  add_foreign_key "characters", "parties"
  add_foreign_key "containers", "parties"
  add_foreign_key "items", "containers"
  add_foreign_key "items", "parties"
end
