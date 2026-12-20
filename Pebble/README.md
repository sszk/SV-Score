# SV Score for Pebble

Pebble Time 2 (emery) and Pebble Round 2 (gabbro) watchapp for viewing the selected SV League match. The phone side, running in the official Pebble app, loads the public schedule and the selected match page; the watch does not parse HTML.

## Build and install

Use Pebble SDK 4.44 or later and pebble-tool 5.5 or later. SDK 4.44 includes both emery and gabbro targets. `package.json` declares the official site Internet permission for manifest version 2.

```sh
cd Pebble
pebble build
pebble install --emulator emery
pebble install --emulator gabbro
```

The bundle is created at `build/Pebble.pbw`. Install it on a watch with `pebble install <device>`. The app must also be paired with the official Pebble mobile app so its PebbleKit JS can make requests. No server is used.

Offline parser and schedule/detail message checks run with `node Pebble/tests/parser.test.js` and `node Pebble/tests/pkjs.test.js`; JavaScript syntax checks use `node --check Pebble/src/pkjs/index.js` and `node --check Pebble/src/pkjs/dom.js`. The app uses a small tree-building HTML tokenizer in `src/pkjs/dom.js`; it has no runtime npm dependency.

## Controls

- UP / DOWN on the score screen switches to the previous or next match in today's schedule. The phone applies the configured minimum interval to the detail request.
- SELECT opens today's match list. UP / DOWN scrolls through all matches for the JST date, and SELECT switches to the highlighted match.
- Hold SELECT on the score screen to request a manual refresh.
- BACK returns to the Pebble launcher.
- In the Pebble app's Settings page, enter favorite team slugs in priority order, separated by commas (initially `himeji`), choose 30/60/120/300 seconds, and enable or disable vibration.

## Data and limitations

- The phone fetches both women's and men's daily AJAX schedule pages, then fetches details only for the selected match. During a match the minimum update interval is 30 seconds. Scheduled matches use a five-minute polling interval.
- The detail parser follows the current selectors in `Sources/ScoreCore/Parser.swift`. If the official page structure changes, the last cached score stays visible and an error is shown.
- A 403 or 429 stops automatic requests. Manual refresh resumes only after `Retry-After` (or a one-hour fallback when the server gives no value). The app does not try to evade access limits.
- PebbleKit JS may pause when iOS backgrounds the Pebble app. Updates and vibration are not guaranteed while the watchapp or its phone companion is not active. Lock-screen and Bluetooth reconnect behavior require device testing.
- If there are no matches today, the phone checks the official home page for the next favorite match to show its score. That future match does not appear in today's list. The Settings page accepts favorite slugs as text and preserves their priority order, but does not yet provide a team catalog or reorder buttons.
- The SDK bundle was compiled for emery and gabbro. Emulator rendering, phone configuration flow, network behavior on a locked iPhone, vibration, and physical watches still need verification. The two display layouts have not been visually tuned against emulator screenshots.

## Project notes

The `.pbw` and build tree are generated locally and are not committed. App publication and repository pushes are outside this project.
