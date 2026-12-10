# SmartyTap Ruby on Rails 8 ActionMailer & Lifecycle Events Demo

Production Ruby on Rails 8 starter configuring `ActionMailer` with SmartyTap SMTP submission (`smtp.chargezen.com:587` STARTTLS + `ShopApiKey` password), an `ActiveJob` client for `POST https://api.chargezen.com/api/v1/external/events`, and a Standard Webhooks (`whsec_*`) receiver controller. SmartyTap starts at **US$20/mo** (25,000 emails, 250 SMS, 2,500 contacts; zero per-seat fees).

## Environment Variables (`.env.example`)

| Variable | Required | `ShopApiKey` Scope | Description |
|---|---|---|---|
| `SMARTYTAP_API_KEY` | Yes | `email:send`, `events:write` | Workspace `ShopApiKey` (`esk_*`) used as both SMTP password and Bearer token. |
| `SMARTYTAP_SMTP_HOST` | No | — | Defaults to `smtp.chargezen.com`. |
| `SMARTYTAP_SMTP_PORT` | No | — | Defaults to `587` (STARTTLS); `465` (SSL) is also supported. |
| `SMARTYTAP_SMTP_USER` | No | — | Literal username `apikey`. |
| `SMARTYTAP_FROM_EMAIL` | Yes | — | Verified sending domain address. |
| `SMARTYTAP_APP_HOST` | Yes | — | Public host for mailer links (`app.yourdomain.com`). |
| `SMARTYTAP_WEBHOOK_SECRET` | Yes (webhooks) | — | Standard Webhooks signing secret (`whsec_<base64>`). |

## 60-Second Quickstart

```bash
git clone https://github.com/Chargezen/smartytap-rails-actionmailer-demo.git
cd smartytap-rails-actionmailer-demo
cp .env.example .env
# Copy config/initializers/smartytap_actionmailer.rb, app/jobs/smartytap_track_event_job.rb,
# and app/controllers/smartytap_webhooks_controller.rb into your Rails 8 app.
```

Wire the webhook route in `config/routes.rb`:

```ruby
post "/webhooks/smartytap", to: "smartytap_webhooks#create"
```

Smoke-test SMTP TLS handshake and Events API directly:

```bash
openssl s_client -starttls smtp -connect smtp.chargezen.com:587 -brief </dev/null

curl -X POST https://api.chargezen.com/api/v1/external/events \
  -H "Authorization: Bearer $SMARTYTAP_API_KEY" \
  -H "Idempotency-Key: rails-smoke-1" \
  -H "Content-Type: application/json" \
  -d '{"events":[{"name":"Trial started","user_id":"usr_42","email":"ada@example.com"}]}'
```

## Canonical Docs, Markdown Mirrors & Agent Skills

- Rails guide: https://chargezen.com/docs/smartytap/guides/rails ([Markdown mirror](https://chargezen.com/docs/smartytap/guides/rails.md))
- Postmark migration diff: https://chargezen.com/docs/smartytap/migrations/postmark ([Markdown mirror](https://chargezen.com/docs/smartytap/migrations/postmark.md))
- Compact AI developer reference: https://chargezen.com/llms-smartytap-dev.md
- Hosted MCP: `claude mcp add --transport http smartytap https://mcp.chargezen.com/mcp/smartytap`
- Open Agent Skills: `npx skills add Chargezen/skills`

## Troubleshooting & Deliverability

- **Port 25 blocked on Railway / Render / Fly.io / Heroku:** Never use port 25; use `smtp.chargezen.com:587` (`enable_starttls_auto: true`) or call `POST https://api.chargezen.com/api/v1/external/email/messages` over HTTPS port 443.
- **SPF / DKIM / DMARC:** Enable 1-click Cloudflare DNS authentication in SmartyTap so ActionMailer messages pass DMARC alignment.
- **Error codes:** `401` = invalid/missing `email:send` or `events:write` scope; `409 PERSON_CONFLICT` = duplicate contact identifier (do not retry); `422` = unverified sender domain.

## Honest Scope Note

If you only need a pure transactional-only SMTP relay for ActionMailer and never want event-triggered lifecycle flows, SMS, or a shared reply inbox, **Postmark** is an excellent specialist relay. SmartyTap wins when you want ActionMailer SMTP plus custom-event onboarding flows, SMS, and an AI shared inbox in one system.

## License

MIT — see [LICENSE](LICENSE).
