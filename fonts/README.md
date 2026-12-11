# Licensed fonts

The owner's licensed typefaces (Suffix Serif, by Jen Wagner Co.) are kept here encrypted, because the repo is public and a font licence that covers use in the app doesn't cover handing out the files. Never commit a font file in the clear: `.gitignore` refuses `*.otf`, `*.ttf`, `*.woff`, `*.woff2` and `Binnacle/Fonts/`.

- `*.otf.gpg`: each font, converted from the owner's WOFF files to OpenType (CFF outlines, unchanged) and encrypted to the key below.
- `fonts-public-key.asc`: the public half of a key made only for these files. Anyone can encrypt a new font with it; only the private half decrypts.
- The private half lives only in the repository secret `BINNACLE_FONTS_KEY` (Settings → Secrets and variables → Actions). CI imports it, decrypts the fonts into `Binnacle/Fonts/` before building, and the app registers whatever it finds there. Without the secret (a fork, a local build), the fonts are skipped and the app falls back to its system faces.

To add a weight the owner sends (for example Suffix Serif Regular), convert it to OpenType if it's WOFF, then:

```sh
gpg --import fonts/fonts-public-key.asc
gpg --batch --trust-model always --encrypt --recipient 4EECBF3A5174FA1C63B14380E7436FB8FF6F9BB7 \
  --output fonts/SuffixSerif-Regular.otf.gpg SuffixSerif-Regular.otf
```

Weights here: Light, Light Italic, Italic (400), Bold (800) and Bold Italic. Missing so far: Regular (400 upright), and Medium or SemiBold if the family has them. The figures are proportional old-style, with no tabular set, so readouts that change live (the heading, distances) stay in a face with even figures.
