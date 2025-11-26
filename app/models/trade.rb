class Trade < ApplicationRecord
  belongs_to :rebalancing_event
  belongs_to :portfolio
  belongs_to :security

  validates :trade_type, presence: true
  validates :quantity, presence: true, numericality: true
  validates :price, presence: true, numericality: true
  validates :executed_at, presence: true
end


