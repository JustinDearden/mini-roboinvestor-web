require "net/http"
require "uri"
require "json"

module MarketData
  class PortfolioSimulationClient
    def initialize(base_url: ENV["SIMULATOR_API_URL"] || "http://localhost:8080")
      @base_url = base_url
    end

    def backfill_simulation(symbols:, mode: "SERIES", days: 1, seed: nil)
      path = "/api/v1/backfill"
      uri = URI.parse(File.join(@base_url, path))
      payload = {
        symbols: symbols,
        mode: mode.to_s.upcase,
        days: days.to_i,
        seed: seed
      }.compact
      req = Net::HTTP::Post.new(uri)
      req["Content-Type"] = "application/json"
      req.body = JSON.dump(payload)

      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      res = http.request(req)
      raise "Simulator error: HTTP #{res.code}" unless res.is_a?(Net::HTTPSuccess)
      JSON.parse(res.body)
    end
    def simulate(portfolio_id:, symbols:, seed: nil, result_type: "close")
      path = result_type.to_s == "series" ? "/api/v1/simulations/portfolio" : "/api/v1/quotes/close"
      uri = URI.parse(File.join(@base_url, path))
      payload = {
        portfolioId: portfolio_id,
        symbols: symbols,
        seed: seed,
        resultType: result_type
      }.compact
      req = Net::HTTP::Post.new(uri)
      req["Content-Type"] = "application/json"
      req.body = JSON.dump(payload)

      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      res = http.request(req)
      raise "Simulator error: HTTP #{res.code}" unless res.is_a?(Net::HTTPSuccess)
      JSON.parse(res.body)
    end
  end
end
