# Licensed fonts

The owner's licensed typefaces (Suffix Serif, by Jen Wagner Co.) are kept here encrypted, because the repo is public and a font licence that covers use in the app doesn't cover handing out the files. Never commit a font file in the clear: `.gitignore` refuses `*.otf`, `*.ttf`, `*.woff`, `*.woff2` and `Binnacle/Fonts/`.

- `*.otf.gpg`: each font, converted from the owner's WOFF files to OpenType (CFF outlines, unchanged) and encrypted to the key below.
- `fonts-public-key.asc`: the public half of a key made only for these files. Anyone can encrypt a new font with it; only the private half decrypts.
- The private half lives only in the repository secret `BINNACLE_FONTS_KEY` (Settings → Secrets and variables → Actions). CI's "Licensed fonts" step (`.github/workflows/build.yml`) imports it into a throwaway keyring and decrypts the fonts into `Binnacle/Fonts/` before building; the synchronized folder bundles them, and nothing decrypted is uploaded. The app registers them for one launch, only with `-demo -type suffix` (`FontShelf` in `Binnacle/Design/Theme.swift`), so the type specimen can show them; no other screen uses them yet. Without the secret (a fork, a local build) or if decryption fails, the build goes ahead without them and `-type suffix` keeps the system faces.

To add a weight the owner sends (for example Suffix Serif Regular), convert it to OpenType if it's WOFF, then:

```sh
gpg --import fonts/fonts-public-key.asc
gpg --batch --trust-model always --encrypt --recipient 4EECBF3A5174FA1C63B14380E7436FB8FF6F9BB7 \
  --output fonts/SuffixSerif-Regular.otf.gpg SuffixSerif-Regular.otf
```

Weights here, each with its italic: Thin (100), Light (300), Regular (400), Medium (500), Semibold (600) and Bold (800): the whole family as the owner has it. The figures are proportional old-style in every weight, with no tabular or lining set (checked: no `tnum`, `lnum` or digit alternates), so readouts that change live (the heading, distances) need even spacing done by the app or a face with even figures.

What the family offers (metrics, features, figures, coverage, how each weight holds up at phone sizes) and a suggested role map: `docs/type.md`, with specimen sheets in `docs/type/specimens/`.
