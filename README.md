# Tower Toss

**[Play it in your browser](https://harry0052.github.io/tower-toss/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original physics stacking game for phones, built with **Godot 4.7** and
GDScript.

Toss silly everyday things onto a wobbling tower and see how high it goes.
Each throw, pick one of two objects: a toaster, a cheese wedge, a bar of
soap, a rubber duck, a washing machine. Put your finger on it, pull back (a
dotted arc shows exactly where it will fly), and let go. Then watch the tower
wobble and settle. Only the settled height counts.

Things that slide off the pedestal are slips. Two in one throw is a collapse,
and three in all end the tower; or tap the tick when you're happy with it.
Points come from every new centimetre, from each kind of object that stays on,
and from bullseye landings near the middle. Heavy things squash, round things
roll, and soap and sleds are very slippery. Every record is saved as a
postcard photo.

Three packs (Kitchen, Toybox, Garden shed) open at 150 cm and 180 cm, and new
skies open as your towers grow. Casual mode allows one small nudge after
every throw.

Portrait only, and fully offline. There are no accounts, ads, analytics,
purchases or links.

| Tower Toss | Pull back and toss | Stack it high | Will it wobble? | Postcard records | Silly objects | Your best towers | New packs and skies |
|---|---|---|---|---|---|---|---|
| ![](store/screenshots/01_tower_toss.png) | ![](store/screenshots/02_pull_back_and_toss.png) | ![](store/screenshots/03_stack_it_high.png) | ![](store/screenshots/04_will_it_wobble.png) | ![](store/screenshots/05_postcard_records.png) | ![](store/screenshots/06_silly_objects.png) | ![](store/screenshots/07_your_best_towers.png) | ![](store/screenshots/08_new_packs_and_skies.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:**
  - Automated tests of the rules and the real physics:
    - the same flick, as a share of the screen, throws exactly as hard on any phone, and the aim arc is the real flight (T01);
    - nothing new reaches the pad until the tower has settled (T02);
    - waiting objects collide with nothing, while thrown ones stay on the objects layer with continuous collision (T03);
    - pause freezes the physics, and starting over or leaving frees every body (T04);
    - only the settled height counts, never a flight's peak (T05);
    - the short haptic is skipped when vibration is off (T06);
    - shapes match collisions, scoring and slips, records and unlocks, save repair, wild throws.
  - A content report in which a careful builder plays every pack with real physics, and every object is tossed alone onto the pedestal.
  - An automated play-through with real finger throws, at four portrait screen sizes, with larger text and on a simulated notched phone. It covers:
    - picking an offer, throwing and settling;
    - pause, and the app sent to the background;
    - "Done", the result and its postcard;
    - starting over;
    - the collection, the postcards, and casual mode in the settings.

    On every screen it checks that no text is smaller than 16 px, that all text has enough contrast, that every button is at least 48 px, and that nothing leads outside the game.
  - A 20-minute random-input soak.
  - A debug Android build.

  Numbers and raw evidence are in [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:**
  - Play by real people on a physical phone.
  - How the sound actually sounds.
  - Physics on every phone model.

  See [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md).
- **Needs you:** developer accounts, signing keys, a final bundle identifier and the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

- **Pick** one of the two objects at the bottom; it appears on the pad at the left.
- **Throw.** Put your finger on it, pull back, aim with the dotted arc and let go. The power bar shows how hard.
- **Wait for the settle.** The next object comes only when everything has come to rest (or after a few seconds of wobbling). The height shown is the settled height.
- **Slips.**
  - Something sliding off the pedestal is a slip.
  - Two slips from one throw is a collapse, and three slips in all end the tower.
- **Done.** Tap the tick to keep the tower as it is.
- **Score.**
  - 10 points for every new centimetre.
  - A bonus the first time each kind of object stays on, and for landing near the middle.
  - A combo for throws in a row that stay.
- **Progress.** The Toybox pack opens at 150 cm, and the Garden shed at 180 cm. Sunset and night skies open at 200 cm and 400 cm. Every record is saved as a postcard.
- **Settings:**
  - music and sound volumes;
  - vibration;
  - reduce motion;
  - larger text;
  - casual mode (one nudge after each throw);
  - reset progress.

## Run it

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build).
2. Open `project.godot` in the editor and press Play, or from a terminal:

```bash
godot --path .
```

## Tests

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

The second command exits non-zero if any test fails. The automated
play-through needs a display (use `xvfb-run` on a headless box):

```bash
tools/run_bot.sh bot_smoke.gd /tmp/tower-shots 390x844
```

`tools/collect_evidence.sh` runs everything and refreshes `docs/evidence/`.
`tools/make_test_report.py` then rebuilds `docs/TEST_REPORT.md` from it.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, a tower, the collection, the postcards
scripts/core/           boot, palette, content loading, the save model
scripts/game/           the throw maths and aim arc, object outlines, the settle judge, a tower's scoring, records
scripts/ui/             screens, the physics arena (its own world, camera and pad), thrown bodies, object drawings
kit/                    shared foundation: save file, audio, screen flow, clock, widgets, test tools
data/                   objects.json (the packs and their objects, skies, tuning)
assets/                 fonts (OFL), synthesised audio, icons
tests/                  headless tests (with real physics) and play-test bot scenarios
tools/                  content and asset tools (tower report, audio, icons, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

Each object's outline (`scripts/game/shapes.gd`) is used to draw it, to build
its collision shape and to measure its height. What you see is what collides
and what counts.

## Making objects

- Objects are a shape, a mass, a friction and a bounce in `data/objects.json`.
- After a change, play every pack again with real physics:

```bash
godot --headless --path . --script res://tools/tower_report.gd
```

- Sound is rendered by `tools/make_audio.py`, and icons by `tools/make_icons.gd`.

## Browser preview

The playable page linked at the top is the game's real web export (Godot,
single-threaded, so it runs on plain static hosting) inside a phone-frame page.
It lives on the `gh-pages` branch and is served by GitHub Pages. To rebuild it:

```bash
tools/make_web_preview.sh /tmp/preview
```

Then commit the contents of that folder to `gh-pages`. Progress in the browser
is saved in the browser's own storage.

## Credits and licences

Game design, objects, code, art and audio in this repository are original to
this project. See [LICENSE.md](LICENSE.md) for terms and third-party notices:
the Godot Engine, and the Nunito and Fredoka fonts under the SIL Open Font
License. The design brief this was built from is kept as
[GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
