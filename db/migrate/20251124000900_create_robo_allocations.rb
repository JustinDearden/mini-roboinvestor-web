class CreateRoboAllocations < ActiveRecord::Migration[8.1]
  def change
    create_table :robo_allocations do |t|
      t.references :robo_strategy, null: false, foreign_key: true
      t.references :security, null: false, foreign_key: true
      t.decimal :target_weight, null: false, precision: 5, scale: 4

      t.timestamps
    end

    add_index :robo_allocations, [ :robo_strategy_id, :security_id ], unique: true, name: "index_robo_allocations_on_strategy_and_security"
  end
end
