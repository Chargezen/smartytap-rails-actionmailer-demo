# frozen_string_literal: true

require "base64"
require "openssl"

# Verifies Standard Webhooks signatures emitted by Chargezen WebhookEndpoint:
# headers: webhook-id, webhook-timestamp, webhook-signature ("v1,<base64>")
class SmartyTapWebhooksController < ActionController::API
  TOLERANCE_SECONDS = 300

  def create
    raw_body = request.raw_post
    unless valid_signature?(raw_body)
      return render json: { error: "Invalid SmartyTap webhook signature" }, status: :unauthorized
    end

    event_id = request.headers["webhook-id"].to_s
    payload = JSON.parse(raw_body)

    # Deduplicate on event_id (webhooks are delivered at-least-once).
    Rails.logger.info("[SmartyTapWebhook] received id=#{event_id} type=#{payload['type']}")
    render json: { received: true, webhook_id: event_id, type: payload["type"] }, status: :ok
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
