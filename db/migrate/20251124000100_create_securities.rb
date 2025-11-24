class CreateSecurities < ActiveRecord::Migration[8.1]
  def change
    create_table :securities do |t|
      t.string :symbol, null: false
      t.string :name, null: false
      t.string :security_type, null: false, default: "stock"
      t.string :exchange
      t.string :currency, null: false, default: "USD"
      t.boolean :is_active, null: false, default: true

      t.timestamps
    end

    add_index :securities, :symbol, unique: true
    add_index :securities, :security_type
    add_index :securities, :is_active
  end
end


