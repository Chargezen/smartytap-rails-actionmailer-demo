# frozen_string_literal: true

require "base64"
require "json"
require "openssl"

# Receives SmartyTap email event webhooks (Settings > API keys > Webhooks) and verifies their
# Standard Webhooks signature: headers webhook-id, webhook-timestamp and webhook-signature ("v1,<base64>").
#
# Route: post "/webhooks/smartytap", to: "smarty_tap_webhooks#create"
#
# Body: { "id", "type", "timestamp", "data" }. For email events, data.email holds
# { id, message_id, idempotency_key, from, to }, and email.bounced adds data.bounce { type, reason }.
class SmartyTapWebhooksController < ActionController::API
  TOLERANCE_SECONDS = 300

  def create
    raw_body = request.raw_post
    unless valid_signature?(raw_body)
      return render json: { error: "Invalid SmartyTap webhook signature" }, status: :unauthorized
    end

    payload = JSON.parse(raw_body)
    return render json: { error: "Expected a JSON object" }, status: :bad_request unless payload.is_a?(Hash)

    # webhook-id is the same on every retry: skip an id you have already handled.
    event_id = request.headers["webhook-id"].to_s
    email = payload.dig("data", "email") || {}
    bounce = payload.dig("data", "bounce") || {}

    Rails.logger.info(
      "[SmartyTapWebhook] id=#{event_id} type=#{payload['type']} to=#{email['to']} " \
      "bounce_type=#{bounce['type']}"
    )

    # Answer 2xx quickly (within 10 seconds); do slow work in a job.
    head :ok
  rescue JSON::ParserError
    render json: { error: "Body is not valid JSON" }, status: :bad_request
  end

  private

  def valid_signature?(raw_body)
    secret = ENV["SMARTYTAP_WEBHOOK_SECRET"].to_s
    webhook_id = request.headers["webhook-id"].to_s
    timestamp = request.headers["webhook-timestamp"].to_s
    header = request.headers["webhook-signature"].to_s
    return false if [secret, webhook_id, timestamp, header].any?(&:empty?)

    ts = Integer(timestamp, 10)
    return false if (Time.now.to_i - ts).abs > TOLERANCE_SECONDS

    key = Base64.strict_decode64(secret.delete_prefix("whsec_"))
    expected = Base64.strict_encode64(OpenSSL::HMAC.digest("sha256", key, "#{webhook_id}.#{timestamp}.#{raw_body}"))

    header.split.any? do |token|
      next false unless token.start_with?("v1,")

      ActiveSupport::SecurityUtils.secure_compare(expected, token.delete_prefix("v1,"))
    end
  rescue ArgumentError
    false
  end
end
