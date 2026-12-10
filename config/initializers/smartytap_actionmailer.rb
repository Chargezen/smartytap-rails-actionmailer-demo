# frozen_string_literal: true

# Drop this into config/environments/production.rb (Rails 8+).
# Uses SmartyTap MailService::ApiKeySubmission over port 587 STARTTLS (safe on Railway/Render/Fly.io).
Rails.application.configure do
  config.action_mailer.delivery_method = :smtp
  config.action_mailer.raise_delivery_errors = true
  config.action_mailer.default_url_options = {
    host: ENV.fetch("SMARTYTAP_APP_HOST", "app.yourdomain.com"),
    protocol: "https"
  }

  config.action_mailer.smtp_settings = {
    address: ENV.fetch("SMARTYTAP_SMTP_HOST", "smtp.chargezen.com"),
    port: ENV.fetch("SMARTYTAP_SMTP_PORT", "587").to_i,
    user_name: ENV.fetch("SMARTYTAP_SMTP_USER", "apikey"),
    password: ENV.fetch("SMARTYTAP_API_KEY"),
    authentication: :plain,
    enable_starttls_auto: true,
    open_timeout: 10,
    read_timeout: 15
  }
end
