# Sundry's art

Nothing here goes into the AddOn's package. It is under [Sundry's license](../../addons/Sundry/LICENSE).

| File | What it is |
| --- | --- |
| `draw.ts` | Draws the pouch of the icon: a small leather pouch tied with a cord. Our own drawing, no picture of anyone else's |
| `pouch.png` | What it draws, 400 x 400, in gray. `scripts/jewel.ts` gives it the colors and the dark tile |
| `thanks.ts` | Draws the star and the ring of the thank-you card, white, straight into `addons/Sundry/Media`. `build` writes them, `check` compares |

After a change run `bun tools/sundry-art/draw.ts`, then `bun scripts/icons.ts build`.

`bun scripts/thanks-card-sheet.ts` draws the card in each of its states into `dist/sheets/thanks-card.png`, and names the lines that are cut. Give it a font file to try another font.

The mascot on the Overview page unpacks such a pouch: see [tools/overview/README.md](../overview/README.md).
