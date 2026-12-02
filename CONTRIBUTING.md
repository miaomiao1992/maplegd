# Contributing to Maple.GD

The project has one measure of success: a player who knows Classic World cannot tell the difference. That
shapes everything below.

## The most useful things you can do

1. **Transcribe real NPC dialogue.** 174 lines across 54 scripts still show a stand-in behind a red
   **[TODO_DIALOG]** tag, because Classic World runs those scripts on its server and the text is not in the
   client files. No Godot knowledge needed — see [docs/todo-dialogue.md](docs/todo-dialogue.md).
2. **Report inaccuracies.** A screenshot or recording of the live client beside Maple.GD doing it
   differently is worth more than a paragraph describing it. Check
   [docs/intentional-differences.md](docs/intentional-differences.md) first: some differences are on purpose.
3. **Fix something in [docs/known-differences.md](docs/known-differences.md)** — that list is the open work,
   written down with what is known and what is guessed.

## Getting set up

[docs/getting-started.md](docs/getting-started.md) walks through it: Godot 4.8-beta2, godot-sqlite, and
converting the assets from your own Classic World installation. Most of the test suite needs those assets,
so convert before you expect green.

## House style

- **The formatter decides layout.** GDQuest GDScript Formatter at 120 columns (`src/addons/`). Wrap with
  parentheses, never backslashes.
- **US spelling** in identifiers, comments and docs: `color`, `behavior`, `defense`, `center`.
- **UI is nodes.** Windows are `.tscn` scenes with Labels, TextureRects and LineEdits, styled through the
  generated theme (`UiTheme.apply`, `UiColors`, `UiFontTypes`) — not `_draw()` calls and not per-node
  overrides.
- **Never name a method after a Godot built-in** such as `get_path` or `get_name`; the built-in silently
  wins.
- **Comments say why, and cite the source.** "Live CW does X" or the rule it implements — not the history of
  the bug that led there. That belongs in the commit message.
- Some comments cite `decomp/spec/*.md`. Those are private reverse-engineering notes that are not published,
  so you cannot open them; treat such a comment as "this behavior was taken from the client itself, not
  guessed". You never need the notes to work on the code.

## Tests

GUT, from `src/`:

```bash
test/run_tests.sh                                           # everything, about 70 s
test/run_tests.sh -gdir=res://test/unit/life -ginclude_subdirs
test/run_tests.sh -gselect=test_roll_attack
UPDATE_SNAPSHOTS=1 test/run_tests.sh -gselect=test_status_bar
```

`GODOT=<path to the console exe>` picks the engine. Many tests are snapshots of what the UI draws: if your
change moves a pixel on purpose, update the snapshot in the same commit so the diff shows it.

Also run the warnings check, which the test suite does not cover:

```bash
<godot> --headless --path src -d --script res://debug/warnings_check.gd
```

If you added a script with a new `class_name`, run `<godot> --headless --path src --import` first. Until the
class cache knows the name, the check reports it as undeclared — and with `-d` that error sits at the
debugger prompt instead of exiting.

## Pull requests

- One change per pull request, with the reasoning in the description.
- Say where a behavior came from: a live recording, a screenshot, a fan site, or an assumption. An honest
  "I guessed this" is fine and useful; an unsourced claim of accuracy is not.
- Keep the working tree clean: no leftover debug harnesses, no committed exports.
- Tests and the warnings check pass, and the formatter has run.

## Scope

Maple.GD recreates Classic World. Changes that make it a different or "better" game — rebalanced numbers,
new content, quality-of-life the real client does not have — are usually out of scope, with the deliberate
exceptions already listed in
[docs/intentional-differences.md](docs/intentional-differences.md). If you think something belongs on that
list, say so in an issue first; that page is a record of decisions, and adding to it is one.
