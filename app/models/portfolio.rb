class Portfolio < ApplicationRecord
  has_many :portfolio_holdings, dependent: :destroy
  has_many :securities, through: :portfolio_holdings
  has_many :portfolio_contributions, dependent: :destroy
  has_many :rebalancing_events, dependent: :destroy
  has_many :trades, dependent: :destroy

  belongs_to :robo_strategy, optional: true

  validates :name, presence: true
  validates :base_currency, presence: true
end


