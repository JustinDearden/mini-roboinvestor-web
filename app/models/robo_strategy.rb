class RoboStrategy < ApplicationRecord
  has_many :robo_allocations, dependent: :destroy
  has_many :securities, through: :robo_allocations
  has_many :portfolios, dependent: :nullify
  has_many :rebalancing_events, dependent: :nullify
  accepts_nested_attributes_for :robo_allocations, allow_destroy: true,
    reject_if: proc { |attrs| attrs["security_id"].blank? || attrs["target_weight"].blank? }

  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :drift_threshold_pct, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 1 }
  validate :validate_allocation_weights_sum_to_one

  private

  def validate_allocation_weights_sum_to_one
    relevant_allocations = robo_allocations.reject(&:marked_for_destruction?)
    return if relevant_allocations.empty?

    sum = relevant_allocations.map(&:target_weight).compact.map { |w| BigDecimal(w.to_s) }.reduce(0.to_d, :+)
    if (sum - 1.to_d).abs > BigDecimal("0.0005")
      errors.add(:base, "Allocations must sum to 1.0 (current: #{sum.to_f.round(3)})")
    end
  end
end
