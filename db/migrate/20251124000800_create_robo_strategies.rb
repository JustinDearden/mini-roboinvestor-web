class CreateRoboStrategies < ActiveRecord::Migration[8.1]
  def change
    create_table :robo_strategies do |t|
      t.string :name, null: false
      t.text :description
      t.boolean :is_preset, null: false, default: false
      t.decimal :drift_threshold_pct, null: false, default: 0.05, precision: 5, scale: 4
      t.boolean :active, null: false, default: true

      t.timestamps
    end

    add_index :robo_strategies, :name, unique: true
    add_index :robo_strategies, :active
  end
end


