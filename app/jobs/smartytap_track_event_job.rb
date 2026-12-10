# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

# ActiveJob worker posting product lifecycle events to SmartyTap Events API
# (POST https://api.chargezen.com/api/v1/external/events) to trigger Custom Event flows.
class SmartyTapTrackEventJob < ApplicationJob
  queue_as :default

  retry_on Net::OpenTimeout, Net::ReadTimeout, wait: :polynomially_longer, attempts: 5

  def perform(event_name:, idempotency_key:, email: nil, user_id: nil, phone: nil, properties: {})
    base_url = ENV.fetch("SMARTYTAP_API_BASE_URL", "https://api.chargezen.com").delete_suffix("/")
    api_key = ENV.fetch("SMARTYTAP_API_KEY")
    uri = URI("#{base_url}/api/v1/external/events")

    event = {
      name: event_name,
      email: email,
      user_id: user_id,
      phone: phone,
      time: Time.now.utc.iso8601,
      properties: properties
    }.compact

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = 10
    http.read_timeout = 15

    req = Net::HTTP::Post.new(uri)
    req["Authorization"] = "Bearer #{api_key}"
    req["Content-Type"] = "application/json"
    req["Idempotency-Key"] = idempotency_key
    req.body = { events: [event] }.to_json

    res = http.request(req)
    return JSON.parse(res.body) if res.code.to_i == 202

    raise "SmartyTap Events API error (#{res.code}): #{res.body}"
  end
end
