# Painted pieces

The painted 2.5D look's textures: cards for plants and small detail, pieces laid flat over the ground, ground and rock
tiles, the glowing back layer, and the band's and critters' creatures.

## Where they come from

They are cut from images generated with an image generator from the art seat's prompts. Those generated images are
not in the repository; they live in the untracked `Generated images/pieces/` folder in the project owner's checkout.
`cut.py` finds the pieces on each sheet with a colour key and numbers them. A learned matte (rembg's
`birefnet-general-lite`) then cuts each prop and flat piece from the grey, which keeps the generator's drop shadow and
glow halos out. The creatures keep the colour key, since the band's player-colour masks were tuned on it, and so does the moss,
where the matte leaves a pale rim. Each piece
has its edges cleaned and is written here as lossless WebP. The tiles are lossy WebP at quality 90.

The giant plants and their petals (PROMPTS-9's T1–T3 and O5) and the cliffs (F1a–F1c, F2b) are painted on magenta, not grey, and need no matte. They
are keyed against the background around each pixel, so O5's magenta gradient keys too, and the magenta left in their
edges is taken out of the colour.

To make them again (the model needs about 9 GB, so cap it; it downloads to `~/.rembg/models` the first time):

```sh
systemd-run --user --scope -q -p MemoryMax=10G -p MemorySwapMax=0 uv run assets/painted/cut.py "Generated images/pieces"
```

`cut.py` writes only the pieces the game uses. Pieces it skips keep their place in a sheet's numbering, so `bit9`
is the ninth piece of `props/P4-bits.jpg` even though `bit10` to `bit12` aren't written.

## What's here

| Pieces | Sheet | Use |
| --- | --- | --- |
| `boulder1`-`4`, `tall1`-`3`, `tuft1`-`3`, `mushrooms`, `bit1`-`9` | P6, P7, P8, P3, P4 | upright cards |
| `lantern1`-`2`, `glowcap1`-`3` | P9, P10 | lights at dusk |
| `tree`, `stem1`-`3`, `bell` | T1, T2, T3 | the World's giant plants: a trunk's foot, flower stems, a bell flower |
| `petal1`-`8` | O5 | fallen petals, flat under the flowers |
| `cliff1`-`3`, `cliffend` | F1a-F1c, F2b | the Hollow's cliffs, as flats standing one behind another |
| `moss1`-`7`, `leaf1`-`15`, `edge1`-`3`, `edge5`, `twig1`-`6` | O1, O2, O3, O4 | flat over the ground |
| `floor`, `path`, `rockside`, `rocktop` | G3, G4, R3, R2 | ground and rock tiles |
| `back3` | B3 | glowing back layer |
| `drumback1`-`5`, `tubabeetle1`-`5`, `marimbug1`-`5`, `hornmoth1`-`5`, `squeezebox1`-`5` | D2, A1, A2, A3, S1 | the band, five views each |
| `snail1`-`5` | E1-snail, and E1-snail-side for `snail3` | the World's snail, scaled so its shell is one size in every view |

Each of the band's views has a `_m` mask beside it: the part recoloured in the player's colour. `band.json` holds each
creature's mean masked brightness, so the game can recolour it without changing its shading. Players 1 to 4 are
Squeezebox, Tubabeetle, Marimbug and Hornmoth. Drumback's views are kept but unused.
