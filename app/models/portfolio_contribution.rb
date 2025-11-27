class PortfolioContribution < ApplicationRecord
  belongs_to :portfolio

  validates :amount, numericality: { other_than: 0 }
  validates :contributed_at, presence: true
end
