# Aquí landing direction

1. Problem: make the event experience tangible with warm venue photography and actual participant screens while preserving all existing copy, live data and app routes.
2. Register: Persuade on #/; Operate on event, organizer and projector routes, which retain their dark theme.
3. Frequency: occasional landing visitors need legible 16–18px prose, generous section separation and a short route to joining. Repeated mobile tasks keep existing compact navigation.
4. Hands: mixed desktop and touch; 48px controls, visible keyboard focus, native forms and video controls.
5. Character: warm, not nostalgic; communal, not corporate; editorial, not ornamental.
6. References: Attio's near-white canvas and strong UI weight, interpreted in the user's exact #FAF7F2; Raycast's restrained accent distribution, interpreted as #F5A524 only on actions/ticket detail. These are trait references from ui-craft, not new competitor research.
7. Signature: a solid cream headline panel inset over a full-bleed San Salvador meetup photograph. Product evidence is real video crops, with quiet phone frames.
8. Forbidden: generic rounded card grids, decorative gradients, serif/terracotta styling, repeated uppercase eyebrows, hover lifts, decorative entrance animations, text directly on a busy photo. Cream is explicitly requested, not an automatic default.
9. Tokens: ground #FAF7F2, ink #16130F, muted #655C50, accent #F5A524, surface #EEE7DB, line #B4A998. System sans throughout; 12/14 captions, 16/18 body, 24/32/48 headings, 96/128 brand display. Spacing 4/8/12/16/24/32/48/64/96. Radius 4 controls, 12 media, 32 phone shell. No decorative shadows. Controls 48px. Feedback 120ms, no entrance motion. Phone pixels retain original dark app palette.
10. Family: name, marigold accent, all landing text, live SAL summary, series, forms and dark app styles retained.

## Efficiency before layout
Join: click hero action, focus event code, type code + name, submit (M+P+BB+typing+K+typing+P+BB ≈ 4.15s plus typing and network). Create: same one action to first field, three fields then submit. Keep buttons together and focus/scroll the destination into view. Demo: native video controls in view, one click to pause. No added modal or hidden navigation.

## Direction check
A generic event SaaS would use feature cards and a fabricated UI mockup. This page instead shows the evening venue, the exact participant UI from the 35-second demo, and the existing live SAL feed. Ticket geometry is functional to the swag concept; the rest stays quiet. The user has already selected palette and composition, so no direction approval is needed.

## Asset provenance
Photos are generated editorial illustrations using gpt-image-2 (1536x1024), not documentary evidence of an actual event. Product frames are extracted from demo/aqui-demo.mp4. Image prompts follow the user's three scenes: QR meetup, six-character swag ticket, raffle winner on stage. No logos or readable brand names in generated photos.

## Verification
Extracted inline JavaScript passes node --check. Original app functions from joinPage through boot remain byte-identical. Independent source review confirms all original landing text remains and media paths resolve. Focus outline on the landing header corrected to ink. Generated photos and all three participant crops visually inspected; agenda at 5.7s, raffle result at 20s, swag code at 24s, right-hand 390x844 viewport. JPEG quality 70 via sips.

Browser render gate remains unverified: Playwright Chromium and installed headless shell cannot launch in the sandbox (macOS bootstrap_check_in permission denied); the alternative browser host is unavailable. Desktop/mobile overflow and end-to-end browser interaction cannot be claimed as passed. No git operations.
