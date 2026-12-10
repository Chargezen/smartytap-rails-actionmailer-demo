# SmartyTap Ruby on Rails 8 ActionMailer & Lifecycle Events Demo

Three files you copy into a Rails 8 app:

- `config/initializers/smartytap_actionmailer.rb` sends ActionMailer mail through SmartyTap over SMTP, on your own branded host `smtp.<your-sending-domain>`.
- `app/jobs/smarty_tap_track_event_job.rb` is an ActiveJob that sends product events to `POST https://api.chargezen.com/v1/events`, which can start SmartyTap flows on a "Custom event" trigger.
- `app/controllers/smarty_tap_webhooks_controller.rb` receives SmartyTap email event webhooks and verifies their Standard Webhooks (`whsec_*`) signature.

SmartyTap Starter is **US$20/mo** with 25,000 emails a month and unlimited contacts.

## Environment Variables (`.env.example`)

Create an API key in Chargezen **Settings > API keys**. Its key ID and secret are shown once, when you create it.

| Variable | Required | Key permission | Description |
|---|---|---|---|
| `SMARTYTAP_KEY_ID` | Yes (Events API) | — | The API key's key ID (`ekid_*`), sent as the `X-Chargezen-Key-Id` header. SMTP doesn't use it. |
| `SMARTYTAP_API_KEY` | Yes | `email:send` (SMTP), `events:write` (Events API) | The API key's secret (`esk_*`): the SMTP password, and the `Authorization: Bearer` token. |
| `SMARTYTAP_API_BASE_URL` | No | — | Defaults to `https://api.chargezen.com/v1`. |
| `SMARTYTAP_SMTP_HOST` | Yes (SMTP) | — | Your `smtp.<your-sending-domain>`, copied from Settings > API keys > "Use this key over SMTP". The initializer does nothing while this is unset. |
| `SMARTYTAP_SMTP_PORT` | No | — | Defaults to `465` (TLS from the first byte). Use `587` or `2525` (STARTTLS) only if that screen lists them. |
| `SMARTYTAP_FROM_EMAIL` | Yes (SMTP) | — | An address on a verified sending domain the key may send from. |
| `SMARTYTAP_APP_HOST` | Yes (SMTP) | — | Public host for links in your emails (`app.yourdomain.com`). |
| `SMARTYTAP_WEBHOOK_SECRET` | Yes (webhooks) | — | Signing secret from Settings > API keys > Webhooks (`whsec_<base64>`). |

The SMTP username is always the word `apikey`, so it isn't a variable.

**Plain Rails does not read `.env`.** Either add `gem "dotenv-rails", groups: [:development, :test]` to your Gemfile (it loads `.env` before initializers run), or set the variables in your host's environment (Render, Fly.io, Heroku, Kamal secrets). Never commit `.env`.

## Before you start: your SMTP host

There is no shared SMTP hostname. Each workspace sends from its own branded host:

1. In **Settings > Domains**, add your sending domain and let its records pass their checks, including the `smtp` record.
2. In **Settings > API keys**, open **Use this key over SMTP**. Copy the host (`smtp.<your-sending-domain>`) and port from there.
3. Sign in with username `apikey` and your key's secret as the password. SmartyTap accepts AUTH PLAIN or AUTH LOGIN, and only after TLS is on.

## Quickstart

```bash
git clone https://github.com/Chargezen/smartytap-rails-actionmailer-demo.git
cd smartytap-rails-actionmailer-demo
cp .env.example .env   # fill it in, then copy .env into your app (it needs dotenv-rails, see above)

# Copy the three files into the same paths in your Rails 8 app:
#   config/initializers/smartytap_actionmailer.rb
#   app/jobs/smarty_tap_track_event_job.rb
#   app/controllers/smarty_tap_webhooks_controller.rb
```

Set the sender in `app/mailers/application_mailer.rb`:

```ruby
default from: ENV.fetch("SMARTYTAP_FROM_EMAIL")
```

Add the webhook route in `config/routes.rb`, then add `https://your-app/webhooks/smartytap` in Settings > API keys > Webhooks:

```ruby
post "/webhooks/smartytap", to: "smarty_tap_webhooks#create"
```

Send an event from your app:

```ruby
SmartyTapTrackEventJob.perform_later(
  event_name: "Trial started",
  idempotency_key: "trial-started-#{user.id}",
  user_id: user.id.to_s,
  email: user.email,
  properties: { plan: "pro" }
)
```

### Smoke tests

Check the TLS handshake against your own host (use the host and port from Settings > API keys):

```bash
# Port 465: TLS from the first byte
openssl s_client -connect smtp.yourdomain.com:465 -brief </dev/null
# Port 587 or 2525, only if listed: STARTTLS
openssl s_client -starttls smtp -connect smtp.yourdomain.com:587 -brief </dev/null
```

Send a test event (answers `202` with `{"created_count":1,"duplicate_count":0}`):

```bash
curl -X POST https://api.chargezen.com/v1/events \
  -H "X-Chargezen-Key-Id: $SMARTYTAP_KEY_ID" \
  -H "Authorization: Bearer $SMARTYTAP_API_KEY" \
  -H "Idempotency-Key: rails-smoke-1" \
  -H "Content-Type: application/json" \
  -d '{"events":[{"name":"Trial started","user_id":"usr_42","email":"ada@example.com"}]}'
```

## Webhooks

Each webhook body is `{ "id", "type", "timestamp", "data" }`. Email events carry `data.email` with `id`, `message_id`, `idempotency_key`, `from` and `to` (the recipient the event is about); `email.bounced` adds `data.bounce` with `type` (`hard`, `soft` or null) and `reason`. Email topics: `email.delivered`, `email.delayed`, `email.bounced`, `email.complained`, `email.failed`, `email.rejected`, `email.opened`, `email.clicked`, `email.unsubscribed`, `email.replied`.

`webhook-id` stays the same on every retry, so skip ids you have already handled. Answer 2xx within 10 seconds; failed deliveries are retried. The controller answers `401` for a bad signature and `400` for a body that isn't JSON.

## Docs

- Rails guide: https://chargezen.com/docs/smartytap/guides/rails
- Postmark migration: https://chargezen.com/docs/smartytap/migrations/postmark
- Compact developer reference for AI agents: https://chargezen.com/llms-smartytap-dev.md
- Hosted SmartyTap MCP server for Claude Code: `claude mcp add --transport http smartytap https://mcp.chargezen.com/mcp/smartytap`
- Agent skills: `npx skills add Chargezen/skills` (index at https://chargezen.com/.well-known/agent-skills/index.json)

## Troubleshooting & Deliverability

- **Can't connect to SMTP:** check the host is your own `smtp.<your-sending-domain>` from Settings > API keys, and that its `smtp` record passes on Settings > Domains. Port 465 needs TLS from the first byte (`tls: true`, which the initializer sets for 465); 587 and 2525 need STARTTLS.
- **Port 25 blocked on Railway / Render / Fly.io / Heroku:** SmartyTap never uses port 25 for submission. Use 465, or send over HTTPS with `POST https://api.chargezen.com/v1/email/messages`.
- **SMTP `538` "Start TLS before signing in":** your client tried to sign in before TLS. Use port 465, or STARTTLS on 587/2525.
- **SPF / DKIM / DMARC:** add your sending domain in Settings > Domains and publish the records it lists so your mail passes DMARC alignment.
- **HTTP status codes:**
  - `401`: the key ID or secret is missing or wrong (or the key was revoked or expired). Send both headers.
  - `403`: the key lacks the permission (`email:send` or `events:write`). Add it in Settings > API keys.
  - `422`: the request was refused. The email API answers `{"error":"message"}` (for example, a From address that isn't on a verified domain the key may use); the Events API answers `{"error":{"code","message","failure"}}`.
  - `409 PERSON_CONFLICT` comes only from `POST /v1/people`, when the email or phone belongs to another person. Don't retry it.

## Honest Scope Note

If you only need a transactional-only SMTP relay for ActionMailer and never want event-triggered lifecycle flows, SMS, or a shared reply inbox, **Postmark** is an excellent specialist relay. SmartyTap fits when you want ActionMailer SMTP plus custom-event onboarding flows, SMS, and a shared inbox in one system.

## License

MIT — see [LICENSE](LICENSE).
