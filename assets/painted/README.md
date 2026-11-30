# Painted pieces

The painted 2.5D look's textures: cards for plants and small detail, pieces laid flat over the ground, ground and rock
tiles, the glowing back layer, and the band's creatures.

## Where they come from

They are cut from images generated with an image generator from the art seat's prompts. Those generated images are
not in the repository; they live in the untracked `Generated images/2_5D/` folder in the project owner's checkout.
`cut.py` keys each piece out of its flat grey background, splits sheets into numbered pieces, cleans the edges and
writes the result here as WebP (lossy colour at quality 90, lossless alpha).

To make them again:

```sh
uv run assets/painted/cut.py "Generated images/2_5D"
```

`cut.py` writes only the pieces the game uses. Pieces it skips keep their place in a sheet's numbering, so `bit9`
is the ninth piece of `P4.jpg` even though `bit10` to `bit12` aren't written.

## What's here

| Pieces | Sheet | Use |
| --- | --- | --- |
| `boulder1`-`4`, `tall1`-`3`, `tuft1`-`3`, `mushrooms`, `bit1`-`9` | P6, P7, P8, P3, P4 | upright cards |
| `lantern1`-`2`, `glowcap1`-`3` | P9, P10 | lights at dusk |
| `moss1`-`7`, `leaf1`-`15`, `edge1`-`3`, `edge5`, `twig1`-`6` | O1, O2, O3, O4 | flat over the ground |
| `floor`, `path`, `rockside`, `rocktop` | G3, G4, `Gemini_Generated_Image_72b1…`, R2 | ground and rock tiles |
| `back3` | B3 | glowing back layer |
| `front` | P5 | blurred framing grass in front of the camera |
| `drumback1`-`5`, `tubabeetle1`-`5`, `marimbug1`-`5`, `hornmoth1`-`5` | D2, A1, A2, A3 | the band, five views each |

Each creature view has a `_m` mask beside it: the part recoloured in the player's colour. `band.json` holds each
creature's mean masked brightness, so the game can recolour it without changing its shading. Players 1 to 4 are
Drumback, Tubabeetle, Marimbug and Hornmoth.
