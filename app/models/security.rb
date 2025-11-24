class Security < ApplicationRecord
  has_many :price_histories, dependent: :destroy
  has_many :portfolio_holdings, dependent: :destroy
  has_many :trades, dependent: :restrict_with_error
  has_many :robo_allocations, dependent: :destroy
  enum :security_type, {
    stock: "stock",
    etf: "etf",
    fund: "fund",
    crypto: "crypto",
    benchmark: "benchmark"
  }, validate: true, prefix: true

  validates :symbol, presence: true, uniqueness: { case_sensitive: false }
  validates :name, presence: true
  validates :currency, presence: true
  validates :security_type, presence: true

  before_validation :normalize_symbol

  private

  def normalize_symbol
    self.symbol = symbol&.strip&.upcase
  end
end
