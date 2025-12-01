class AddSectionToRoboAllocations < ActiveRecord::Migration[8.1]
  def change
    add_column :robo_allocations, :section, :string
    add_index :robo_allocations, [ :robo_strategy_id, :section ]
  end
end
