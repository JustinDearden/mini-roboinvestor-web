class RoboStrategy < ApplicationRecord
  has_many :robo_allocations, dependent: :destroy
  has_many :securities, through: :robo_allocations
  has_many :portfolios, dependent: :nullify
  has_many :rebalancing_events, dependent: :nullify

  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :drift_threshold_pct, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 1 }
end


