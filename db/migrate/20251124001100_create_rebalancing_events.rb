class CreateRebalancingEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :rebalancing_events do |t|
      t.references :portfolio, null: false, foreign_key: true
      t.references :robo_strategy, null: true, foreign_key: true
      t.string :triggered_by, null: false, default: "manual"
      t.decimal :total_value_before, precision: 18, scale: 2
      t.decimal :total_value_after, precision: 18, scale: 2
      t.datetime :executed_at, null: false
      t.json :before_allocations
      t.json :after_allocations
      t.text :notes

      t.timestamps
    end

    add_index :rebalancing_events, :executed_at
    add_index :rebalancing_events, :triggered_by
  end
end


