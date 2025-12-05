class PriceHistory < ApplicationRecord
  belongs_to :security
  belongs_to :portfolio, optional: true

  validates :price_date, presence: true
  validates :close, numericality: true, allow_nil: true
end
