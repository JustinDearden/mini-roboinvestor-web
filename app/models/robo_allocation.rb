class RoboAllocation < ApplicationRecord
  belongs_to :robo_strategy
  belongs_to :security

  validates :target_weight, presence: true, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 1 }
end


