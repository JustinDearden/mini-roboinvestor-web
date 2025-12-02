# frozen_string_literal: true

require "time"

module Securities
  class ImportFromSymbol
    Result = Struct.new(:security, :created_security, :price_points_imported, :updated_date, keyword_init: true)

    def initialize(client: MarketData::AlphaVantageClient.new)
      @client = client
    end

    def call(symbol, mode: "quote")
      raise ArgumentError, "symbol required" if symbol.to_s.strip.empty?
      raise "Market data client not configured (missing API key)" unless @client.enabled?

      symbol_up = symbol.to_s.strip.upcase

      # 1) Find or initialize the security first to avoid extra API calls when updating
      security = Security.find_or_initialize_by(symbol: symbol_up)
      created_security = security.new_record?

      # Only call SYMBOL_SEARCH to enrich metadata when creating or when fields are missing
      if created_security || security.name.blank? || security.currency.blank? || security.security_type.blank?
        search = @client.search_symbol(symbol_up)
        best = pick_best_match(search, symbol_up)
        name = best&.dig("2. name") || security.name || symbol_up
        raw_type = best&.dig("3. type")
        currency = best&.dig("8. currency") || security.currency || "USD"
        exchange = best&.dig("4. region") # Region is the closest field we can map

        attrs = {
          name: name,
          security_type: map_type(raw_type),
          currency: currency,
          exchange: exchange
        }
        security.assign_attributes(attrs)
        security.save!
      end

      imported = 0
      last_updated_date = nil
      case mode
      when "quote"
        quote = @client.global_quote(symbol_up)
        data = quote["Global Quote"] || {}
        # Some responses return {} when throttled or symbol invalid
        if data.present?
          price_date = Date.parse(data["07. latest trading day"]) rescue Date.current
          # If we've already imported a quote snapshot for this date, skip to avoid duplicates
          already_imported_today = security.price_histories.where(price_date: price_date)
                                       .where("source LIKE ?", "alpha_vantage_quote:%")
                                       .exists?
          unless already_imported_today
            snapshot_source = "alpha_vantage_quote:#{Time.current.utc.strftime("%Y%m%d%H%M%S")}"
            ph = security.price_histories.find_or_initialize_by(price_date: price_date, source: snapshot_source)
            ph.open = decimal_or_nil(data["02. open"])
            ph.high = decimal_or_nil(data["03. high"])
            ph.low = decimal_or_nil(data["04. low"])
            ph.close = decimal_or_nil(data["05. price"])
            ph.adjusted_close = nil
            ph.volume = data["06. volume"]&.to_i
            ph.save!
            imported += 1
          end
          last_updated_date = price_date
        end
      when "daily_compact", "daily_full"
        output = mode == "daily_full" ? "full" : "compact"
        # 2) Import daily adjusted time series
        series = @client.daily_adjusted(symbol_up, outputsize: output)
        ts = series["Time Series (Daily)"] || {}
        raise "No daily data returned for #{symbol_up} (check API key, symbol, or rate limit)" if ts.nil? || ts.empty?

        ts.each do |date_str, values|
          price_date = Date.parse(date_str) rescue nil
          next unless price_date

          ph = security.price_histories.find_or_initialize_by(price_date: price_date)
          ph.open = decimal_or_nil(values["1. open"])
          ph.high = decimal_or_nil(values["2. high"])
          ph.low = decimal_or_nil(values["3. low"])
          ph.close = decimal_or_nil(values["4. close"])
          ph.adjusted_close = decimal_or_nil(values["5. adjusted close"])
          ph.volume = values["6. volume"]&.to_i
          if ph.changed?
            ph.save!
            imported += 1
          end
        end
        last_updated_date = ts.keys.map { |d| Date.parse(d) rescue nil }.compact.max
      when "intraday_5min"
        # Aggregate available 5-minute bars into per-day OHLC rows and store into daily table
        series = @client.intraday(symbol_up, interval: "5min", outputsize: "compact")
        key = series.keys.find { |k| k.start_with?("Time Series (") }
        ts = key ? series[key] : nil
        ts ||= {}
        raise "No intraday data returned for #{symbol_up} (check API key, symbol, or rate limit)" if ts.empty?
        # Group bars by calendar date and upsert each day
        by_date = Hash.new { |h, k| h[k] = [] }
        ts.each do |ts_string, values|
          date_str = ts_string.split(" ").first
          begin
            d = Date.parse(date_str)
            by_date[d] << values
          rescue ArgumentError
            next
          end
        end
        # Only process the most recent few days to avoid excessive churn
        by_date.keys.sort.last(5).each do |d|
          bars = by_date[d]
          next if bars.empty?
          opens = bars.sort_by { |v| v } # placeholder to keep stable order below
          ordered = bars # bars are just values; we need an order. Re-extract with timestamps for proper order:
        end
        # Rebuild with timestamps to sort reliably
        by_date_sorted = Hash.new { |h, k| h[k] = [] }
        ts.each do |ts_string, values|
          date_str = ts_string.split(" ").first
          begin
            d = Date.parse(date_str)
            by_date_sorted[d] << [ Time.parse(ts_string), values ]
          rescue ArgumentError
            next
          end
        end
        by_date_sorted.keys.sort.last(5).each do |d|
          ordered = by_date_sorted[d].sort_by { |(t, _)| t }
          opens = ordered.map { |(_, v)| decimal_or_nil(v["1. open"]) }.compact
          highs = ordered.map { |(_, v)| decimal_or_nil(v["2. high"]) }.compact
          lows = ordered.map { |(_, v)| decimal_or_nil(v["3. low"]) }.compact
          closes = ordered.map { |(_, v)| decimal_or_nil(v["4. close"]) }.compact
          volumes = ordered.map { |(_, v)| v["5. volume"]&.to_i }.compact

          ph = security.price_histories.find_or_initialize_by(price_date: d)
          ph.open = opens.first if opens.any?
          ph.high = highs.max if highs.any?
          ph.low = lows.min if lows.any?
          ph.close = closes.last if closes.any?
          ph.adjusted_close = nil
          ph.volume = volumes.sum if volumes.any?
          if ph.changed?
            ph.save!
            imported += 1
          end
        end
        last_updated_date = by_date_sorted.keys.sort.last
      else
        raise ArgumentError, "Unsupported import mode: #{mode}"
      end

      Result.new(security: security, created_security: created_security, price_points_imported: imported, updated_date: last_updated_date)
    end

    private

    def pick_best_match(search, desired_symbol)
      matches = search.is_a?(Hash) ? search["bestMatches"] : nil
      return nil unless matches.is_a?(Array) && matches.any?

      exact = matches.find { |m| m["1. symbol"].to_s.upcase == desired_symbol }
      exact || matches.first
    end

    def map_type(raw)
      case raw.to_s.downcase
      when "equity" then "stock"
      when "etf" then "etf"
      when "fund" then "fund"
      when "crypto", "cryptocurrency" then "crypto"
      else
        "stock"
      end
    end

    def decimal_or_nil(val)
      return nil if val.nil? || val.to_s.strip == ""
      BigDecimal(val.to_s)
    end
  end
end
