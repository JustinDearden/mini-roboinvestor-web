require "net/http"
require "uri"
require "json"

module MarketData
  class PortfolioSimulationClient
    def initialize(base_url: ENV["SIMULATOR_API_URL"] || "http://localhost:8080")
      @base_url = base_url
    end

    def simulate(portfolio_id:, symbols:, seed: nil, result_type: "close")
      uri = URI.parse(File.join(@base_url, "/portfolio-simulations"))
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



