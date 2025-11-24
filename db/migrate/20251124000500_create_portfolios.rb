class CreatePortfolios < ActiveRecord::Migration[8.1]
  def change
    create_table :portfolios do |t|
      t.string :name, null: false
      t.text :description
      t.string :base_currency, null: false, default: "USD"
      t.timestamps
    end

    add_index :portfolios, :name
  end
end


