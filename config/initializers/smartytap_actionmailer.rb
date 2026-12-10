# frozen_string_literal: true

# Sends ActionMailer mail through SmartyTap over SMTP. Copy this file to config/initializers/ in your app.
# It does nothing until SMARTYTAP_SMTP_HOST is set, so you choose the environments that use it by where
# you set that variable. When it applies, it replaces the delivery method set in config/environments/*.rb.
#
# Copy the host and port from Chargezen Settings > API keys > "Use this key over SMTP". The host is your
# own smtp.<your-sending-domain>, shown there once that domain's smtp record passes its check on
# Settings > Domains. Port 465 is TLS from the first byte; 587 and 2525 use STARTTLS when the screen lists them.
# Username: the word apikey. Password: the secret of an API key that can send email (email:send).
# The From address must be on a verified sending domain the key may send from: set it in ApplicationMailer,
#   default from: ENV.fetch("SMARTYTAP_FROM_EMAIL")
if ENV["SMARTYTAP_SMTP_HOST"].present?
  ActiveSupport.on_load(:action_mailer) do
    port = Integer(ENV.fetch("SMARTYTAP_SMTP_PORT", "465"), 10)

    settings = {
      address: ENV.fetch("SMARTYTAP_SMTP_HOST"),
      port: port,
      user_name: "apikey",
      password: ENV.fetch("SMARTYTAP_API_KEY"),
      authentication: :plain, # SmartyTap accepts AUTH PLAIN or LOGIN, only after TLS is on
      open_timeout: 10,
      read_timeout: 15
    }
    if port == 465
      settings[:tls] = true # TLS from the first byte
    else
      settings[:enable_starttls] = true # 587 / 2525: require STARTTLS before signing in
    end

    self.delivery_method = :smtp
    self.smtp_settings = settings
    self.raise_delivery_errors = true
    self.default_url_options = { host: ENV.fetch("SMARTYTAP_APP_HOST"), protocol: "https" }
  end
end
