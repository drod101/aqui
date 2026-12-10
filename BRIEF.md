# Build brief — Aquí (read PRD.md first for the why)

Hackathon rules that bind: everything built today; public repo; **commit after every working step
(many small commits, message `type: what`)**; it must work on a phone; Spanish UI.

Secrets: `~/.config/hackathon/.env` (SUPABASE_ACCESS_TOKEN, SUPABASE_PROJECT_REF, SUPABASE_PUBLISHABLE_KEY,
OPENAI_API_KEY). Never write a secret value into the repo. The publishable key MAY go in web/index.html (it is public by design).
Project URL: https://luthcffqhdpepsezzaqp.supabase.co
Run SQL: `curl -s -X POST https://api.supabase.com/v1/projects/$SUPABASE_PROJECT_REF/database/query -H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN" -H "Content-Type: application/json" -d @payload.json` with payload `{"query": "..."}`.
Deploy function: `npx -y supabase@latest functions deploy import-agenda --remote=$SUPABASE_PROJECT_REF --use-api --no-verify-jwt --yes` (run from repo root). OPENAI_API_KEY is already a Supabase secret.
Anonymous sign-in is already enabled.

TOOLS — ALLOWED: shell, curl, npx, node, deno, git. FORBIDDEN: Claude-in-Chrome, computer-use, any browser
automation, installing global packages, pushing to GitHub (the orchestrator pushes), touching files outside this repo.

## Contract (backend and frontend both build to this — do not change names)

Tables (public): `series(id uuid, name, organizer_code, created_by, created_at)`;
`series_admins(series_id, user_id)`;
`events(id uuid, series_id, city, name, join_code unique upper, organizer_code, created_by, created_at)`;
`members(event_id, user_id default auth.uid(), display_name, role 'participant'|'organizer', joined_at, pk(event_id,user_id))`;
`items(id, event_id null, series_id null, type 'talk'|'content'|'announcement'|'activity', title, body, speaker, starts_at text, url, created_at)`;
`raffles(id, event_id, prize, status 'open'|'drawn', winner_user_id, winner_name, drawn_at, created_at)`;
`raffle_entries(raffle_id, user_id, display_name, created_at, pk(raffle_id,user_id))`;
`swag(id, event_id, label, digital_code null, reserved_for null, reserved_name null, pickup_code unique upper 6 chars, picked_up_at null, created_at)`.

Column privacy: anon/authenticated may NOT select `events.organizer_code`, `series.organizer_code` (revoke table select, grant
column select on the rest). Frontend therefore always lists columns explicitly.

RLS on every table:
- series, events: select for everyone.
- members: select if `is_member(event_id)`. No insert/update/delete policies (RPC only).
- items: select if (event_id and is_member(event_id)) or (series_id and in_series(series_id)); insert/delete if
  (event_id and is_organizer(event_id)) or (series_id and is_series_admin(series_id)).
- raffles: select if is_member(event_id); insert/update if is_organizer(event_id).
- raffle_entries: select if member of the raffle's event. Inserts via RPC only.
- swag: select if reserved_for = auth.uid() or is_organizer(event_id); delete if is_organizer(event_id). Writes via RPC.
- series_admins: select own rows.

Helper functions (security definer, `set search_path = public`, stable): `is_member(e uuid)`, `is_organizer(e uuid)`
(organizer member, or event/series creator), `is_series_admin(s uuid)`, `in_series(s uuid)` (member of any event in it, or admin).

RPCs (security definer; Spanish error messages via `raise exception`):
- `join_event(p_code text, p_name text) returns uuid` — upsert member as participant (keep organizer role if already organizer).
- `become_organizer(p_event uuid, p_code text, p_name text) returns boolean`.
- `become_series_admin(p_series uuid, p_code text) returns boolean`.
- `create_event(p_city text, p_name text, p_series uuid, p_display text) returns uuid` — creator becomes organizer.
- `organizer_code(p_event uuid) returns text` — only for organizers.
- `enter_raffle(p_raffle uuid) returns boolean` — member, raffle open; name from members.
- `draw_raffle(p_raffle uuid) returns jsonb {winner_name, winner_user_id, prize}` — organizer, random entry, once only.
- `add_swag(p_event uuid, p_label text, p_qty int, p_codes text) returns int` — organizer; if p_codes has lines, one row per line with digital_code, else p_qty rows.
- `swag_available(p_event uuid) returns table(label text, available int, total int)` — members.
- `claim_swag(p_event uuid, p_label text) returns jsonb` — one per label per person; atomic (`for update skip locked`); 'Agotado' when none.
- `mark_picked_up(p_event uuid, p_code text) returns jsonb {label, name}` — organizer; errors: 'Código no válido', 'No está reservado', 'Ya fue entregado a las HH:MI' (America/El_Salvador).
- `release_unclaimed(p_event uuid) returns int` — organizer; un-reserve not-picked-up items and regenerate their pickup_code.
- `series_counts(p_series uuid) returns table(event_id uuid, city text, join_code text, members bigint)` — public.

Realtime: add items, raffles, raffle_entries, swag, members to publication `supabase_realtime`.

Seed: series id `00000000-0000-0000-0000-0000000b0d10`, name `Supabase Builder Day · 10 dic 2026`; one event per city with
join_code = city code: Seoul SEL, Singapore SIN, Peshawar PEW, Nouakchott NKC, London LON, Rosario ROS, Santiago SCL,
Manta MEC, New York City NYC, Toronto YTO, San Salvador SAL, Austin AUS, Mexico City MEX, San Francisco SFO.
Event name `Builder Day <city>`.

Edge Function `import-agenda` (Deno, `npm:@supabase/supabase-js@2`, CORS for all origins): body `{event_id, text?, url?}`.
Uses the caller's Authorization header; `rpc('is_organizer')` must be true (else 403). If url, fetch it and strip tags
(cap 20k chars). Calls OpenAI chat completions `gpt-5.4-mini`, `response_format: json_object`, returning
`{items:[{type,title,speaker,starts_at,body,url}]}` (Spanish, keep original names). Inserts up to 40 items with the
caller's client (RLS applies). Returns `{inserted:n}`.

Frontend `web/index.html` — one file, no build step, supabase-js v2 UMD from jsdelivr, QR images from
`https://api.qrserver.com/v1/create-qr-code/?size=320x320&data=<url>`. Signs in anonymously on load. Hash routes:
`#/` home (join with code + name · create event · link to Builder Day series) · `#/j/CODE` join · `#/e/ID` event ·
`#/o/ID/CODE` claim organizer · `#/s/ID` series.
Event screen tabs: **Agenda** (talk/content/activity) · **Anuncios** · **Sorteos** (enter; winner shown; if I won, full-screen
"¡Ganaste!") · **Swag** (reserve by label with availability; my items show a big pickup code, digital code, "Entregado ✓")
· **Organizar** (organizers only: big QR + join link + organizer link; paste agenda text or URL → import-agenda; post
announcement; create raffle, entry counts, draw; add swag; summary per label reserved/picked up/unclaimed; type a pickup
code → mark handed over with result; release unclaimed). Series screen: cities with live member counts (poll 5 s), join buttons.
Realtime: one channel per event on items/raffles/swag/members/raffle_entries filtered by event_id → reload and re-render;
toast "Nuevo anuncio" / "Ganó <name>: <prize>".
Look: dense, dark, high contrast, system font, one accent (#3ecf8e), large tap targets for the main action, no gradients,
no emoji decoration, no Supabase logo. Must read well at 375 px wide.
