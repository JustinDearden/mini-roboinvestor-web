class PortfolioContribution < ApplicationRecord
  belongs_to :portfolio

  validates :amount, numericality: { greater_than: 0 }
  validates :contributed_at, presence: true
end


