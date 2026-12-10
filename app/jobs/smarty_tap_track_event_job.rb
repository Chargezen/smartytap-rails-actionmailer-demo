# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

# Sends one product event to SmartyTap (POST https://api.chargezen.com/v1/events), which can start
# flows that use the "Custom event" trigger.
#
#   SmartyTapTrackEventJob.perform_later(
#     event_name: "Trial started", idempotency_key: "trial-started-#{user.id}",
#     user_id: user.id.to_s, email: user.email, properties: { plan: "pro" }
#   )
#
# Needs an API key with events:write: its key ID in SMARTYTAP_KEY_ID and its secret in SMARTYTAP_API_KEY.
class SmartyTapTrackEventJob < ApplicationJob
  # 429 and 5xx answers, and timeouts, are worth retrying with the same Idempotency-Key.
  class RetryableError < StandardError; end

  queue_as :default

  retry_on Net::OpenTimeout, Net::ReadTimeout, RetryableError, wait: :polynomially_longer, attempts: 5

  def perform(event_name:, idempotency_key:, email: nil, user_id: nil, phone: nil, properties: {})
    base_url = ENV.fetch("SMARTYTAP_API_BASE_URL", "https://api.chargezen.com/v1").delete_suffix("/")
    uri = URI("#{base_url}/events")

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
    req["X-Chargezen-Key-Id"] = ENV.fetch("SMARTYTAP_KEY_ID")
    req["Authorization"] = "Bearer #{ENV.fetch('SMARTYTAP_API_KEY')}"
    req["Content-Type"] = "application/json"
    req["Idempotency-Key"] = idempotency_key
    req.body = { events: [event] }.to_json

    res = http.request(req)
    code = res.code.to_i
    return JSON.parse(res.body) if code == 202 # { "created_count" => 1, "duplicate_count" => 0 }

    message = "SmartyTap Events API error (#{code}): #{res.body}"
    raise RetryableError, message if code == 429 || code >= 500

    # 401 = key ID or secret missing or wrong; 403 = the key lacks events:write;
    # 422 = the event is invalid. Retrying won't help, so this fails the job.
    raise message
  end
end
