# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

module MarketData
  class AlphaVantageClient
    BASE_URL = "https://www.alphavantage.co/query"

    def initialize(api_key: ENV["ALPHA_VANTAGE_API_KEY"])
      @api_key = api_key
    end

    def enabled?
      @api_key.to_s.strip != ""
    end

    # Docs: https://www.alphavantage.co/documentation/#symbolsearch
    # Returns a hash with "bestMatches"
    def search_symbol(keyword)
      params = {
        function: "SYMBOL_SEARCH",
        keywords: keyword.to_s.strip,
        apikey: @api_key
      }
      get_json(params)
    end

    # Docs: https://www.alphavantage.co/documentation/#dailyadj
    # Returns a hash with "Time Series (Daily)"
    def daily_adjusted(symbol, outputsize: "compact")
      params = {
        function: "TIME_SERIES_DAILY_ADJUSTED",
        symbol: symbol.to_s.strip.upcase,
        outputsize: outputsize,
        apikey: @api_key
      }
      get_json(params)
    end
 
    # Docs: https://www.alphavantage.co/documentation/#intraday
    # Returns a hash with "Time Series (5min)" (or chosen interval)
    def intraday(symbol, interval: "5min", outputsize: "compact")
      params = {
        function: "TIME_SERIES_INTRADAY",
        symbol: symbol.to_s.strip.upcase,
        interval: interval,
        outputsize: outputsize,
        apikey: @api_key
      }
      get_json(params)
    end

    # Docs: https://www.alphavantage.co/documentation/#latestprice
    # Returns a hash with "Global Quote"
    def global_quote(symbol)
      params = {
        function: "GLOBAL_QUOTE",
        symbol: symbol.to_s.strip.upcase,
        apikey: @api_key
      }
      get_json(params)
    end

    private

    def get_json(params)
      uri = URI.parse(BASE_URL)
      uri.query = URI.encode_www_form(params)

      http = Net::HTTP.new(uri.host, uri.port)
      if uri.scheme == "https"
        http.use_ssl = true
        http.verify_mode = OpenSSL::SSL::VERIFY_PEER
        store = OpenSSL::X509::Store.new
        store.set_default_paths
        http.cert_store = store
      end
      http.open_timeout = 10
      http.read_timeout = 20

      request = Net::HTTP::Get.new(uri.request_uri)
      request["User-Agent"] = "mini-roboinvestor-web/alpha-vantage"

      response = http.request(request)
      raise "Alpha Vantage error: HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)
      json = JSON.parse(response.body)
      if json.is_a?(Hash) && json["Information"]
        raise "Alpha Vantage info: #{json["Information"]}"
      end
      if json.is_a?(Hash) && json["Note"]
        # API throttling note
        raise "Alpha Vantage rate limit: #{json["Note"]}"
      end
      if json.is_a?(Hash) && json["Error Message"]
        raise "Alpha Vantage error: #{json["Error Message"]}"
      end
      json
    rescue OpenSSL::SSL::SSLError => e
      raise(
        "SSL error connecting to Alpha Vantage: #{e.message}. " \
        "On macOS, ensure your CA bundle is configured. Example:\n" \
        "  export SSL_CERT_FILE=$(brew --prefix)/etc/openssl@3/cert.pem\n" \
        "Then restart the Rails server."
      )
    end
  end
end


