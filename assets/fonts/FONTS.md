# Fonts and their licences

Every font file in this folder is redistributed with the app, so the licence has
to ship with it. Keep this table and `LICENSES/` in sync when a font is added.

## Active font switch

The active body, heading and button source is the readable Nunito variable font.
Both `font_body.tres` and `font_display.tres` point to it, so scene headings and
code-built labels stay in sync. No pixel font is used or shipped.

| File | Used for | Licence | Upstream |
| --- | --- | --- | --- |
| `debug/Nunito-Variable.ttf` | active body, heading and button font | SIL OFL 1.1 (`debug/Nunito-OFL.txt`) | https://fonts.google.com/specimen/Nunito |
| `CMUTypewriter-Regular.ttf` | retained legacy asset; not active | SIL OFL 1.1 (`LICENSES/CMUTypewriter-OFL.txt`) | https://fontlibrary.org/en/font/cmu-typewriter |
| `Kalam-Regular.ttf` | script accents | SIL OFL 1.1 (`LICENSES/OFL-1.1.txt`) | https://fonts.google.com/specimen/Kalam |
| `Kalam-Bold.ttf` | script accents | SIL OFL 1.1 (`LICENSES/OFL-1.1.txt`) | https://fonts.google.com/specimen/Kalam |
| `Montserrat-ExtraBold.ttf` | retained legacy asset; not active | SIL OFL 1.1 (`LICENSES/OFL-1.1.txt`) | https://github.com/JulietaUla/Montserrat |
| `Montserrat-Bold.ttf` | retained legacy asset; not active | SIL OFL 1.1 (`LICENSES/OFL-1.1.txt`) | https://github.com/JulietaUla/Montserrat |
| `Montserrat-SemiBold.ttf` | retained legacy asset; not active | SIL OFL 1.1 (`LICENSES/OFL-1.1.txt`) | https://github.com/JulietaUla/Montserrat |

## Copyright lines

OFL 1.1 asks for the copyright notice alongside the licence. When a font is
added or updated, paste its upstream copyright statement here:

- **CMU Typewriter** — Copyright (c) 2003-2009, Andrey V. Panov
- **Nunito** — Copyright 2014 The Nunito Project Authors (https://github.com/googlefonts/nunito)
- **Montserrat** — Copyright (c) 2011, The Montserrat Project Authors (https://github.com/JulietaUla/Montserrat)
- **Kalam** — _add the line from the Google Fonts download_

The three Google Fonts files were already in the project without their licence
text; `LICENSES/OFL-1.1.txt` covers the licence itself, and the copyright lines
above still need filling in for strict compliance.
