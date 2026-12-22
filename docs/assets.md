# Third-party and AI-generated assets

Every asset we did not make by hand is listed here. Steam requires the game to disclose AI-generated content, and
third-party assets must allow use in a commercial game.

## Third-party

| Asset | Path | Source | Licence | Added |
|---|---|---|---|---|
| Stylized Nature MegaKit (Standard), by Quaternius | `assets/Stylized Nature Megakit/` | https://quaternius.com/packs/stylizednaturemegakit.html | CC0 1.0 | 2026-01-26 (re-added 2026-11-20) |
| Dialogue Manager 3.10.4, by Nathan Hoad | `addons/dialogue_manager/` | https://github.com/nathanhoad/godot_dialogue_manager (tag v3.10.4, the last release for Godot 4.6) | MIT (`addons/dialogue_manager/LICENSE`) | 2026-11-23 |

The MegaKit excludes five textures that no model uses (`Leaf_Pine.png`, `Leaves_GiantPine_C.png`,
`Leaves_NormalTree.png`, `Leaves_TwistedTree.png` and `Rocks_Desert_Diffuse.png`).

Dialogue Manager is the `addons/dialogue_manager/` folder of that tag; the repository's `examples/` and `tests/`
folders, outside it, are not included. Its two C# files (`DialogueManager.cs` and
`example_balloon/ExampleBalloon.cs`) are left out, since the game is GDScript. The game's balloon,
`src/ui/dialogue/`, is a copy of the add-on's example balloon, so updating the add-on doesn't overwrite it.

`icon.png` is probably Godot's default project icon, left from the project's creation in 2024. `project.godot` still
names it as the application icon, but it isn't meant as the game's icon.

## Made in-house

| Asset | Path | How | Added |
|---|---|---|---|
| "In Treble", the song's three parts (bass, drums, the rest) | `songs/in_treble/` | Made by Erik Lagerstedt for this game | 2025-06-24 |
| **Placeholder** "Two Notes (placeholder)", three parts of sine tones and noise, until Erik's songs replace it | `songs/placeholder_two_notes/` | Made from generated tones by the build agent's script; nothing taken from elsewhere. Only the game run from its source loads it (`Songs.PLACEHOLDER_PREFIX`); leave `songs/placeholder_*` out of exports | 2026-12-21 |
| Note shapes: circle, pentagon, square, triangle | `src/song_track/assets/` | Made by Erik Lagerstedt for this game | 2025-06-29 |

## AI-generated

Every image in `assets/painted/` is cut from images generated with Google generative AI from the art seat's prompts.
Each source sheet's embedded C2PA metadata says "Created by Google Generative AI" and marks it as trained algorithmic
media; it doesn't name the model. The sheets aren't in the repository. How each piece is cut, and from which sheet, is
in [`assets/painted/README.md`](../assets/painted/README.md). The dates are the sheets' dates.

| Files in `assets/painted/` | Model | Date | Done afterwards |
|---|---|---|---|
| Upright cards: `boulder1`-`4`, `tall1`-`3`, `tuft1`-`3`, `mushrooms`, `bit1`-`9` | Google generative AI (model not named) | 2026-11-27 | Cut from the sheets by `cut.py` with a learned matte and cleaned edges. |
| Dusk lights: `lantern1`-`2`, `glowcap1`-`3` | Google generative AI (model not named) | 2026-11-29 | Cut by `cut.py`, as the cards. |
| Giant plants and petals: `tree`, `stem1`-`3`, `bell`, `petal1`-`8` | Google generative AI (model not named) | 2026-12-01 | Cut by `cut.py`, keyed from magenta, with the magenta taken out of their edges. |
| Cliffs: `cliff1`-`3`, `cliffend` | Google generative AI (model not named) | 2026-12-01 | Cut by `cut.py` as the plants, keeping only each cliff's main body. |
| Ground pieces: `moss1`-`7`, `leaf1`-`15`, `edge1`-`3`, `edge5`, `twig1`-`6` | Google generative AI (model not named) | 2026-11-29 | Cut by `cut.py`; the moss keeps the colour key. |
| Tiles and the glowing back layer: `floor`, `path`, `rockside`, `rocktop`, `back3` | Google generative AI (model not named) | 2026-11-27 to 2026-11-29 | Whole sheets, downscaled by `cut.py` and saved as lossy WebP. |
| Stone tops: `stonetops` | Google generative AI (model not named) | 2026-12-04 | The painted tops from one sheet, laid out as an atlas. |
| The band: `drumback`, `tubabeetle`, `marimbug`, `hornmoth` and `squeezebox`, views 1 to 5 each, with their `_m` masks; `band.json` | Google generative AI (model not named) | 2026-11-27 to 2026-12-02 | Cut by `cut.py` with a colour key. The `_m` player-colour masks and `band.json`'s brightness values are computed by `cut.py`. |
| The snail: `snail1`-`5` | Google generative AI (model not named) | 2026-11-30 | The snail critter's five views, cut from two sheets by `cut.py` and scaled so the shell is one size in every view. |
