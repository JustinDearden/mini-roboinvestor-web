class CreatePortfolioContributions < ActiveRecord::Migration[8.1]
  def change
    create_table :portfolio_contributions do |t|
      t.references :portfolio, null: false, foreign_key: true
      t.decimal :amount, null: false, precision: 18, scale: 2
      t.datetime :contributed_at, null: false
      t.string :note

      t.timestamps
    end

    add_index :portfolio_contributions, :contributed_at
  end
end


