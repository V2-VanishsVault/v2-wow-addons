# Lightning Bug's bug and buzz

Nothing here goes into an AddOn's package.

| File | What it is |
| --- | --- |
| `firefly.png` | The bug of the icon and the button (ADR-0129), 400 x 400: one of the flying bugs from the pictures made for the mascot ([how](../overview/README.md)), cut out, without its halo. `bun scripts/icons.ts build` makes the shipped files from it |
| `generate_sound.py [folder]` | Makes `buzz.ogg`. Needs macOS's `afconvert`, or `ffmpeg`. The owner's script from the first prototype |
| `generate_art.py <folder>` | The first bug and ring, white on clear, no longer shipped. Needs Pillow. From the same prototype |

Without a folder `generate_sound.py` writes over the shipped file. Give a folder to listen first: another version of the encoder can give a slightly different file.
