class PortfolioHolding < ApplicationRecord
  belongs_to :portfolio
  belongs_to :security

  validates :quantity, numericality: { greater_than_or_equal_to: 0 }
  validates :average_cost, numericality: true, allow_nil: true
end


