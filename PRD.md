# Aquí — PRD (Supabase Builder Day, San Salvador, 2026-12-10)

**One line:** scan a QR code at an event and you are in: speakers, content, raffles, swag codes,
live announcements. Organizers run it from the same app. Works across cities running the same event.

**The problem (Diego's words):** events send you links to their website, "but when you are HERE then what?"

## Roles
- **Participant:** joins by scanning the event QR. Anonymous sign-in, picks a display name. No install, no account.
- **City organizer:** creates/edits one city's event, posts content and announcements, runs raffles, loads swag codes.
- **Series organizer:** same powers across every city in the series.
- Organizer access = whoever created the event or series, plus anyone who joins with the organizer link (secret code).

## Data (Supabase Postgres)
- `series` (id, name, organizer_code, created_by)
- `events` (id, series_id nullable, city, name, join_code, organizer_code, created_by)
- `members` (event_id, user_id, display_name, role: participant|organizer, joined_at)
- `items` (id, series_id or event_id, type: talk|content|announcement|activity, title, body, speaker, starts_at, url)
- `raffles` (id, event_id or series_id, prize, status: open|drawn, winner_user_id, drawn_at)
- `raffle_entries` (raffle_id, user_id)
- `swag_codes` (id, event_id, code, label, assigned_user_id)

## Security (RLS)
- Members read their event's items/raffles; series-level items visible to every event in the series.
- Only organizers insert/update items, raffles, swag codes; draw a raffle through a server function (fair random, one winner).
- A participant sees only the swag code assigned to them; claiming assigns one unassigned code atomically.

## AI (OpenAI via Edge Function, key in Supabase secrets)
- `import-agenda`: organizer pastes agenda text or a URL → model returns talks/content as JSON → inserted as items.

## Realtime
- Announcements and raffle winners appear on every phone instantly.
- Series page: live check-in counter per city.

## Screens (one mobile-first page, Spanish/English)
- Participant: join (name) → event home (now/next talk, speakers, content, activities) → raffles (enter, winner reveal) → my swag code.
- Organizer: create event → big QR + join link → paste agenda (AI) → post announcement → create raffle → draw → load swag codes.
- Series: city list with live counters.

## Demo script (≤3 min)
1. Show QR on screen; judges scan and join.
2. Paste today's agenda; AI builds the event in seconds.
3. Post an announcement; it lands on every phone.
4. Draw a raffle live; winner's phone lights up.
5. Series view: San Salvador counter moves; second city is a labelled demo joined from the backup phone.

## Pain points seen in the room today → features
- **Reserved swag taken by the wrong people** [Diego, 17:47]: swag reserved for registered attendees was left on the
  tables and others took it. Feature: **swag pickup with proof.** Each reserved item is tied to one attendee; the
  attendee's phone shows a personal pickup QR/code; the organizer scans or types it and marks the item handed over
  (once only). The organizer sees reserved / picked up / unclaimed at a glance, and can release unclaimed items
  to everyone else at a set time.

## Out of scope today
Push notifications, payments, native apps, delivery of physical swag, analytics.

## Stack
Supabase project `hackathon-sv` (Postgres, Auth anonymous, Realtime, Storage, Edge Functions) · OpenAI gpt-5.4-mini · static page on Vercel.

## Feature queue (after the core works)
1. **Virtual conference center** [Diego, 18:00]: not only the main sponsor. An **Expo** tab with every sponsor
   (logo, one line, link, special offer/swag code) and every presenter (talk, slides, links to the content being
   shown in the room). Organizers add sponsors and presenter links; AI agenda import also extracts sponsors.
   Data: items.type gains 'sponsor'; items gains `logo_url`. Ranking: main sponsor first (`tier` text).
2. **Design pass with the ui-craft skill** at ~minute 40, screenshot at 375 px, Diego judges sameness.
