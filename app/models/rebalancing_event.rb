class RebalancingEvent < ApplicationRecord
  belongs_to :portfolio
  belongs_to :robo_strategy, optional: true
  has_many :trades, dependent: :destroy

  enum :triggered_by, {
    deposit: "deposit",
    drift: "drift",
    manual: "manual",
    underperformance: "underperformance"
  }, validate: true

  validates :executed_at, presence: true
end


