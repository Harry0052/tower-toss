# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never played by a person on a phone. | The blueprint's top risks are throws that feel different on different screens, unfair physics and waiting too long for the settle. Throws are in world units (T01), the aim arc is the real flight, and only settled heights count. But only scripted throws have tested this. | Run `docs/MANUAL_TEST.md` on two different phones. |
| 2 | Physics can differ slightly between devices. | Godot's 2D physics is deterministic on one machine but not guaranteed bit-identical across CPUs. Nothing is random and there are no hidden forces, but the same throw may settle a little differently on another phone. | Records only ever compare a player with themselves; note anything that feels off in the manual test. |
| 3 | A deal can offer two hard objects (say, the soap and the duck). | The deal is seeded and fair, and the slippery and round objects are deliberate. But two awkward offers in a row can cost a slip. | Watch the manual test; the deal could avoid pairing the two slipperiest objects. |
| 4 | Audio has not been listened to by a person. | All sounds and the music are synthesised by code and checked only numerically. | Listen on a phone speaker and headphones; tune `tools/make_audio.py`. |
| 5 | Bundle identifier is a placeholder (`com.harry0052.towertoss`). | It cannot be changed after the first store upload. | Decide the final id before uploading. |
| 6 | Only a debug-signed APK was built. | Store builds need a release keystore, and iOS needs a Mac with Xcode. | Follow `docs/EXPORT.md`. |

## P2

| # | Issue | Notes |
|---|---|---|
| 7 | Postcards need real rendering. | Headless runs (the flow test) skip the photo; the play-through checks it. |
| 8 | Three packs, not the blueprint's long-term four. | The release set (blueprint: 3 packs) is met; more objects can be added to `data/objects.json`. |
| 9 | There is no on-screen debug overlay for state transitions (blueprint G0). | Transitions are logged (`App.state_log`) and checked by the flow test instead. |
| 10 | "Larger text" applies from the next screen, not instantly. | A toast says so. |
| 11 | English only. | All text is in `data/objects.json` or the screen scripts. |

## Fixed during the build

- The throwing pad sat below the ground until the camera finished framing the arena, so the first throws counted as slips at once; caught by the play-through. The pad now follows the tower, not the camera.
- A screen-level drag on the physics view went to the viewport container instead of the game; the arena is now a plain control that takes the gestures.
- Waiting for a rendered frame before the postcard photo hung headless runs; the photo is now taken one frame later, and skipped where nothing renders.
