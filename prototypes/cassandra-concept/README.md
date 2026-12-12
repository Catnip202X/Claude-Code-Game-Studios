# CASSANDRA + Clue Board (Godot prototype)

PROTOTYPE - NOT FOR PRODUCTION. Status: in-progress.

## Hypothesis
Observing a scene, clicking a keyword that CASSANDRA flagged, following wiki-style links
(some locked behind facts you must learn elsewhere), and pinning findings to a clue board is
satisfying on its own, and anchor-power drain that rises with heavy CASSANDRA use turns every
search into a decision.

## What is in the slice
- 3 observation scenes with placeholder visuals: a conversation, a newspaper and a radio broadcast.
  Every line is auto-transcribed; keywords are flagged and clickable, so nothing can be missed.
- CASSANDRA: search only finds records you have heard or been linked to; 9 linked entries;
  links can be locked behind facts (shown as `[REDACTED]` with a hint of what to learn).
- Clue board: pin opened records, drag cards; red thread joins pinned records linked by an unlocked link.
- Anchor power: time passing drains 1.0 per beat plus 0.25 per point of recent CASSANDRA load;
  each query or first open costs 1 power and adds load. Values in `data/tuning.json`.
- Goal: pin the Orient Point Tower site (needs the money trail and the broadcast hum).
  The intended path finishes with about 41 of 60 power left.

All story content is placeholder; swap the JSON files in `data/`.

## Run
Godot 4.4+. `godot --path .` (or open `project.godot`).

## Tests
```
godot --headless --path . --import      # once, registers class_names
godot --headless --path . -s tests/run_tests.gd
```
Screenshots (needs a display, e.g. `xvfb-run`):
`godot --path . --resolution 1280x720 -s tests/capture.gd -- evidence`

Evidence screenshots are in `evidence/`.

## Findings
Not playtested by a human yet. Open questions: is 60 power too generous, should facts also come
from observation, and should locked links be visible at all or only felt as missing leads.
