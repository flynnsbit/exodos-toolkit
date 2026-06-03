# README.ANS samples - A8 prototype output

Four sample README.ANS files produced by the A8 prototype generator
(session-state/files/mistereadmeans_proto.py, not committed) against the
virgin eXoDOS v6 metadata at G:\eXoDOS\xml\all\MS-DOS.xml.

Each file is what MyMenu would render fullscreen via DOINFOPOPUP=T when
previewing the game's directory.

| sample | game | notes len | bytes | warnings |
|---|---|---|---|---|
| 01_short_stonkeep.ans   | Stonekeep      |  170 chars | 1757 | 0 |
| 02_long_DOOM.ans        | DOOM           | 4430 chars | 3381 | 1 (truncated to 18 body lines) |
| 03_unicode_BattInse.ans | Battle Insects |  784 chars | 2357 | 0 |
| 04_empty_EGASol88.ans   | EGA-Solitaire  |    0 chars | 1197 | 0 (no body section) |

Encoding: CP437. Line endings: CRLF. ANSI escapes use 16-colour palette.
Each .log file lists the per-sample warning trail (Unicode replacements,
truncations, line overflows).

These samples are the deliverable for A8 (README.ANS specification). They
freeze the layout for Phase D3a (mistereadmeans.py production module).

## Layout

```
+== Title (centred, bright cyan) ==+
| Year / Source / Players / Mode   |
| Genre (own row, can be long)     |
| Developer                        |
| Publisher                        |
+----------------------------------+
| Notes body (wrap 76, cap 18)     |
| ... [...] if truncated ...       |
+----------------------------------+
| Series (semicolon-list)          |
+==================================+
```

## How to view

CP437-encoded ANSI files. On Windows:

```powershell
type 01_short_stonkeep.ans
```

On Linux:

```bash
iconv -f CP437 -t UTF-8 01_short_stonkeep.ans | cat
```

In a DOS environment (the actual target), TYPE works fine.
