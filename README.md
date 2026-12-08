# Email Builder — Marketo Program Cloner

Internal PartsSource Marketing tool: pick a template, fill in a dynamic form
(one field per Marketo **My Token**), and the app clones the Marketo program
and writes your values onto the clone. Human still QAs + approves in Marketo.

**Architecture:** buildless static site (same pattern as PMPM) + its own
Supabase project (`xmkygnefoxhmzcdpypgy` — users managed in Authentication →
Add user, Auto Confirm ON) + one Supabase **Edge Function** (`marketo`)
that holds the Marketo credentials and is the only thing that calls Marketo.

```
Browser (Netlify static)  →  Edge Function 'marketo' (JWT-gated, holds secrets)  →  Marketo REST
                          →  Supabase Postgres (eb_templates, eb_runs)
```

## Setup (one time)

### 1. Marketo (already done — verified by smoke test 2026-07-31)
- API user: `marketingtech@partssource.com` (LaunchPoint custom service).
- REST endpoint: `https://278-GLN-894.mktorest.com`
- App URL (deep links): `https://app-mlm2002.marketo.com`
- Clone destination: **folder 654 "Automated Email Creation"**.

**Registered templates** (each is one row in `eb_templates`; the form is built
from whatever My Tokens the program actually carries, so adding a token in
Marketo adds a field with no code change):

| Program | Name in app | Tokens today |
|---|---|---|
| 1164 | Basic Automated Email | `SubjectLine`, `Headline`, `Subheadline`, `Body Copy`, `CTA` (text) |
| 1238 | PRO Win Announcement | 11 fillable + one `script block` the app filters out |
| 1352 | OnSource Basic Email | 14 text tokens — envelope + every body module |

**Program 1352 token map** (verified against email 1158, 2026-12-08 — every
token is referenced, nothing orphaned):

| Token | Where it lands |
|---|---|
| `from name` / `from address` / `reply address` / `subject line` | email envelope fields |
| `Eyebrow` | uppercase label above the headline |
| `Headline` | `storyHeadline` (h2) |
| `Intro Copy` | `storyBody` |
| `Stat One` / `Stat One Desc` | left stat card |
| `Stat Two` / `Stat Two Desc` | right stat card |
| `Main Copy` | `storyBody2`, the closing copy block |
| `CTA` / `CTA Link` | button label and href (both the HTML and the Outlook VML copy) |

Still hardcoded in 1352 and therefore not form-driven: the hero image and its
link, the OnSource header/footer, and the legal block. The preheader is empty
(`preHeader: null`) — wiring it to a token would add inbox preview text.

**Outstanding 1352 improvements that need the Marketo UI.** Each needs an edit
to email 1158 itself, which the REST API surface available here cannot make —
the token half alone would make things worse, so do both halves together:

1. **Rich text for `Intro Copy` and `Main Copy`.** The modules currently read
   `<p>{{my.Intro Copy}}<br /></p>`. Retyping the token as rich text *without*
   removing that `<p>` wrapper yields nested `<p>` tags as soon as anyone
   enters two paragraphs. Strip the wrapper in `storyBody` / `storyBody2` so
   the module is just the token, then change the token type. The app shows its
   rich text editor automatically for `rich text` tokens.
2. **Hero image.** Replace the hardcoded `src` on `contentImage…` with
   `{{my.Hero Image URL}}` and add that token. Name it with "Image URL" in it
   and the app attaches its upload-to-Design-Studio button (see below).
3. **Preheader.** Set the email's preheader field to `{{my.Preheader}}` and add
   the token, so sends get inbox preview text instead of none.

## Token map (the diagram beside the form)

`tokenMapHtml()` in `js/app.js` draws a miniature of the finished email next to
the builder form, with each token shown as a `{{my.Name}}` chip in the place it
actually lands. Clicking a chip scrolls to that field and flashes it.

It is **keyed by Marketo program id** and deliberately renders nothing for
programs it has not been drawn for — a map is a hand-made mirror of one
specific email's layout, so a generic one would lie. Only 1352 has one today;
`#main` gets the `wide` class and the two-column grid only while a map is
showing, so the other templates keep the original single-column form. Below
1040px the map stacks under the form instead.

To add a map for another template: add a branch to `tokenMapHtml()` returning
that email's layout, built from `tmapChip("<exact token name>")`. Chip labels
are escaped and the click handler only ever receives the normalized key
(`[a-z0-9]`), so token names cannot break out of the markup.

Parts of the email that are **not** token-driven are drawn greyed and labelled
"fixed in template" (the hero image, the footer/legal block) — that is the
quickest way for someone to see what the form cannot change.

## Form field order

Marketo returns My Tokens alphabetically and sets no author order (`sortOrder`
is always null), which would put the CTA button above the subject line.
`envelopeRank()` in `js/app.js` floats the envelope fields — subject, preheader,
from name/address, reply address — to the top and leaves everything else in
Marketo's order. Name matching is normalized, so `SubjectLine` (1164),
`Subject Line` (1238) and `subject line` (1352) all sort the same.

**Instance quirks (baked into the code — don't "fix" them back):**
- `GET/POST /asset/v1/program/{id}/tokens.json` returns **610** here. Token
  reads/writes must use `/asset/v1/folder/{id}/tokens.json` with
  `folderType=Program`.
- Folder ids in Marketo UI URLs (`MF1416A1`) are **not** REST API folder ids —
  always resolve folders via the API (`/asset/v1/folders.json`), not the URL.
- Clone can throw a transient **611 System error**; the Edge Function retries
  once after 3s.

### 2. Smoke test (rerun any time credentials/templates change)
```powershell
.\tools\smoke-test.ps1 -BaseUrl "https://278-GLN-894.mktorest.com" -ClientId "..." -ClientSecret "..." -ProgramId 1164
# add: -CloneTo 654            to test a real clone + token write
# add: -Cleanup                to auto-delete the test clone afterward
```

### 3. Supabase (dashboard, same project as PMPM)
1. SQL Editor → run `db/schema.sql`.
2. Edge Functions → **New function** named `marketo`, paste
   `supabase/functions/marketo/index.ts`, keep **Verify JWT** ON, deploy.
3. On the function, add secrets:
   - `MKTO_BASE_URL` = `https://278-GLN-894.mktorest.com`
   - `MKTO_CLIENT_ID` = (LaunchPoint client id)
   - `MKTO_CLIENT_SECRET` = (LaunchPoint client secret)
   - `MKTO_APP_URL` = `https://app-mlm2002.marketo.com`
4. Templates: `db/schema.sql` inserts the pilot template (program 1164 → folder
   654); `db/add-win-announcement.sql` and `db/add-onsource-basic.sql` add the
   others. `db/setup-all.sql` contains all three. Add more rows later for new
   templates — with 2+ active templates the picker screen appears automatically.

> **Never put the client secret in this repo or in any js/ file.** It lives
> only in the Edge Function secrets.

## Login model (open signup, domain-gated)

Anyone with an `@partssource.com` email self-registers in the app — no admin
step. The domain is the access boundary and is enforced in three places:

1. App signup form (friendly early error).
2. **Edge Function** — rejects any non-`@partssource.com` caller before it
   touches Marketo. This is the real gate; Supabase itself accepts any domain.
3. **RLS** — `eb_templates` / `eb_runs` reads restricted to the same domain
   (`db/upgrade-open-signup.sql`).

Required Supabase settings (Authentication → Sign In / Providers):
- **Allow new users to sign up: ON**
- **Confirm email: OFF** — the built-in Supabase mailer is a dev-only service
  (~2 emails/hour, poor corporate deliverability) and Outlook Safe Links tends
  to mangle the links. With confirmation off, signup signs the user straight
  in. Verify the live state any time:
  `curl -H "apikey: <anon key>" https://<ref>.supabase.co/auth/v1/settings`
  → want `"mailer_autoconfirm": true`, `"disable_signup": false`.

Gotcha: Supabase masks a signup with an already-registered email as a *success*
with `user.identities == []` (anti-enumeration). The app detects that and tells
the user to sign in instead of waiting for an email. There is no password-reset
flow yet — a forgotten password needs an admin reset in the dashboard.

### 4. Hosting
Push to GitHub, add as a new Netlify site (no build command, publish dir = root).
GitHub Pages is blocked by the corporate firewall — use Netlify, same as PMPM.

## Troubleshooting: the app suddenly stopped working

**Symptom:** the site loads but login and everything else fails; `curl` to the
Supabase URL returns HTTP 000 and DNS says "name does not exist".

**Cause:** the Supabase free-tier project **paused for inactivity** (~1 week
with no API traffic). A paused project stops resolving in DNS entirely. This
happened in November 2026 after ~2 months idle.

**Fix:** Supabase dashboard → the project → **Restore / Resume**. Data, users,
Edge Function and secrets all survive a pause. DNS takes a few minutes to come
back. Then re-verify:

```bash
curl -s -o /dev/null -w "%{http_code}\n" -H "apikey: <anon key>" \
  "https://<ref>.supabase.co/rest/v1/eb_templates?select=id&limit=1"   # want 200
```

**Prevention (staying on the free tier):** `.github/workflows/keepalive.yml`
runs daily and **writes** to `eb_heartbeat` (run `db/upgrade-heartbeat.sql`
once to create it), falling back to a read if that table is missing. The write
matters: the project paused on ~26 Nov 2026 — 7 days after a restore — even
though read-only pings had succeeded 3 and 6 days earlier, so a `SELECT` did
not reset Supabase's inactivity clock.

Because one scheduled job is a single point of failure, add a **second,
independent pinger** — a free service like cron-job.org or UptimeRobot hitting
`https://<ref>.supabase.co/rest/v1/eb_templates?select=id&limit=1` with the
anon key as both `apikey` and `Authorization: Bearer` headers. GitHub's
scheduler can be delayed or skipped, and it disables schedules in repos idle
60 days.

**When it fails anyway:** a failing keepalive run emails the repo owner. Those
emails are the early warning — four of them went unread in Nov/Dec 2026 while
the app sat dead. The app itself now detects an unreachable backend on load
and shows users a banner saying it is offline and not their password, so the
failure is at least legible while you restore.

The permanent fix remains Supabase Pro ($25/mo), which never pauses.

**If the project was deleted rather than paused:** create a new Supabase
project, run `db/setup-all.sql` (one idempotent script: tables, RLS, both
templates), then redo the four non-SQL pieces — `js/config.js` URL + anon key,
the `marketo` Edge Function, its secrets, and auth settings (signups ON,
confirm email OFF).

## Token types → form controls
text → input · rich text → built-in rich text editor (toolbar + `</>` raw HTML
view; visual output is sanitized to email-safe tags) · date → date picker ·
number/score → number. Text tokens whose NAME contains "Image URL" also get an
**Upload image** button: the file goes to Marketo Design Studio (folder 976
"Email Builder Uploads" — override via `MKTO_IMAGE_FOLDER_ID` secret) and the
returned public URL fills the field. Fields are pre-filled with the template's
current values; blank = keep template default.

## Pilot scope
In: clone + token fill + audit log. Out: email editing/preview, approvals,
smart campaign activation, sends. Templates are the leverage point — the more
of the email is tokenized, the more the form can drive.
