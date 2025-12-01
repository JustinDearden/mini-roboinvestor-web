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

ActiveRecord::Schema[8.1].define(version: 2025_12_01_010200) do
  create_table "portfolio_contributions", force: :cascade do |t|
    t.decimal "amount", precision: 18, scale: 2, null: false
    t.datetime "contributed_at", null: false
    t.datetime "created_at", null: false
    t.string "note"
    t.integer "portfolio_id", null: false
    t.datetime "updated_at", null: false
    t.index ["contributed_at"], name: "index_portfolio_contributions_on_contributed_at"
    t.index ["portfolio_id"], name: "index_portfolio_contributions_on_portfolio_id"
  end

  create_table "portfolio_holdings", force: :cascade do |t|
    t.decimal "average_cost", precision: 18, scale: 6
    t.datetime "created_at", null: false
    t.integer "portfolio_id", null: false
    t.decimal "quantity", precision: 20, scale: 8, default: "0.0", null: false
    t.integer "security_id", null: false
    t.datetime "updated_at", null: false
    t.index ["portfolio_id", "security_id"], name: "index_holdings_on_portfolio_and_security", unique: true
    t.index ["portfolio_id"], name: "index_portfolio_holdings_on_portfolio_id"
    t.index ["security_id"], name: "index_portfolio_holdings_on_security_id"
  end

  create_table "portfolios", force: :cascade do |t|
    t.boolean "auto_rebalance_on_deposit", default: false, null: false
    t.string "base_currency", default: "USD", null: false
    t.datetime "created_at", null: false
    t.text "description"
    t.string "name", null: false
    t.string "price_feed", default: "alpha_vantage", null: false
    t.integer "robo_strategy_id"
    t.datetime "updated_at", null: false
    t.index ["auto_rebalance_on_deposit"], name: "index_portfolios_on_auto_rebalance_on_deposit"
    t.index ["name"], name: "index_portfolios_on_name"
    t.index ["price_feed"], name: "index_portfolios_on_price_feed"
    t.index ["robo_strategy_id"], name: "index_portfolios_on_robo_strategy_id"
  end

  create_table "price_histories", force: :cascade do |t|
    t.decimal "adjusted_close", precision: 18, scale: 6
    t.decimal "close", precision: 18, scale: 6
    t.datetime "created_at", null: false
    t.decimal "high", precision: 18, scale: 6
    t.decimal "low", precision: 18, scale: 6
    t.decimal "open", precision: 18, scale: 6
    t.integer "portfolio_id"
    t.date "price_date", null: false
    t.integer "security_id", null: false
    t.string "source", default: "alpha_vantage", null: false
    t.datetime "updated_at", null: false
    t.bigint "volume"
    t.index ["portfolio_id"], name: "index_price_histories_on_portfolio_id"
    t.index ["security_id", "portfolio_id", "price_date", "source"], name: "index_price_histories_on_security_portfolio_date_source", unique: true
    t.index ["security_id", "portfolio_id", "price_date"], name: "index_price_histories_on_security_portfolio_and_date"
    t.index ["security_id"], name: "index_price_histories_on_security_id"
    t.index ["source"], name: "index_price_histories_on_source"
  end

  create_table "rebalancing_events", force: :cascade do |t|
    t.json "after_allocations"
    t.json "before_allocations"
    t.datetime "created_at", null: false
    t.datetime "executed_at", null: false
    t.text "notes"
    t.integer "portfolio_id", null: false
    t.integer "robo_strategy_id"
    t.decimal "total_value_after", precision: 18, scale: 2
    t.decimal "total_value_before", precision: 18, scale: 2
    t.string "triggered_by", default: "manual", null: false
    t.datetime "updated_at", null: false
    t.index ["executed_at"], name: "index_rebalancing_events_on_executed_at"
    t.index ["portfolio_id"], name: "index_rebalancing_events_on_portfolio_id"
    t.index ["robo_strategy_id"], name: "index_rebalancing_events_on_robo_strategy_id"
    t.index ["triggered_by"], name: "index_rebalancing_events_on_triggered_by"
  end

  create_table "robo_allocations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "robo_strategy_id", null: false
    t.string "section"
    t.integer "security_id", null: false
    t.decimal "target_weight", precision: 5, scale: 4, null: false
    t.datetime "updated_at", null: false
    t.index ["robo_strategy_id", "section"], name: "index_robo_allocations_on_robo_strategy_id_and_section"
    t.index ["robo_strategy_id", "security_id"], name: "index_robo_allocations_on_strategy_and_security", unique: true
    t.index ["robo_strategy_id"], name: "index_robo_allocations_on_robo_strategy_id"
    t.index ["security_id"], name: "index_robo_allocations_on_security_id"
  end

  create_table "robo_strategies", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.text "description"
    t.decimal "drift_threshold_pct", precision: 5, scale: 4, default: "0.05", null: false
    t.boolean "is_preset", default: false, null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["active"], name: "index_robo_strategies_on_active"
    t.index ["name"], name: "index_robo_strategies_on_name", unique: true
  end

  create_table "securities", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "currency", default: "USD", null: false
    t.string "exchange"
    t.boolean "is_active", default: true, null: false
    t.string "name", null: false
    t.string "security_type", default: "stock", null: false
    t.string "symbol", null: false
    t.datetime "updated_at", null: false
    t.index ["is_active"], name: "index_securities_on_is_active"
    t.index ["security_type"], name: "index_securities_on_security_type"
    t.index ["symbol"], name: "index_securities_on_symbol", unique: true
  end

  create_table "trades", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "executed_at", null: false
    t.integer "portfolio_id", null: false
    t.decimal "price", precision: 18, scale: 6, null: false
    t.decimal "quantity", precision: 20, scale: 8, null: false
    t.integer "rebalancing_event_id", null: false
    t.integer "security_id", null: false
    t.string "trade_type", default: "buy", null: false
    t.datetime "updated_at", null: false
    t.index ["executed_at"], name: "index_trades_on_executed_at"
    t.index ["portfolio_id"], name: "index_trades_on_portfolio_id"
    t.index ["rebalancing_event_id"], name: "index_trades_on_rebalancing_event_id"
    t.index ["security_id"], name: "index_trades_on_security_id"
    t.index ["trade_type"], name: "index_trades_on_trade_type"
  end

  add_foreign_key "portfolio_contributions", "portfolios"
  add_foreign_key "portfolio_holdings", "portfolios"
  add_foreign_key "portfolio_holdings", "securities"
  add_foreign_key "portfolios", "robo_strategies"
  add_foreign_key "price_histories", "portfolios"
  add_foreign_key "price_histories", "securities"
  add_foreign_key "rebalancing_events", "portfolios"
  add_foreign_key "rebalancing_events", "robo_strategies"
  add_foreign_key "robo_allocations", "robo_strategies"
  add_foreign_key "robo_allocations", "securities"
  add_foreign_key "trades", "portfolios"
  add_foreign_key "trades", "rebalancing_events"
  add_foreign_key "trades", "securities"
end
