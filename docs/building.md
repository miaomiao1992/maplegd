# Building

Two export presets live in `src/export_presets.cfg`:

| Preset | Output | What it is |
|---|---|---|
| Windows Client | `build/client/Maple.GD.exe` + `.pck` | What players run |
| Linux Server | `build/server/maplegd_server.x86_64` + `.pck` | The headless dedicated server |

Both need the [converted assets](converting-assets.md) in place first: the assets are most of what goes
into the `.pck`.

## Exporting

From the repository root, with a Godot console executable:

```bash
godot --headless --path src --export-release "Windows Client" ../build/client/Maple.GD.exe
godot --headless --path src --export-release "Linux Server" ../build/server/maplegd_server.x86_64
```

On Windows, `tools/export_game.ps1` does both and then rebuilds and restarts the server's Docker
container:

```powershell
.\tools\export_game.ps1                         # client, server and container
.\tools\export_game.ps1 -ClientOnly
.\tools\export_game.ps1 -ServerOnly -NoDocker
```

`-Godot <path>` picks another engine build.

Expect each export to take a few minutes — the converted assets are around 420 MB. The client `.pck` ends
up near 350 MB, because the `compressed_export` addon stores text resources and scenes as compressed
binary. The server preset strips textures and removes sounds, so its `.pck` is about 75 MB; server code
must therefore never read pixels or play audio.

## Engine templates

The presets name **custom export templates** at `build/templates/`, relative to the project, which are
trimmed builds of the engine: about 32 MB for the client and 37 MB for the server, against a stock
template's much larger footprint. `tools/engine_build/build_templates.ps1` builds them, and they have to
be rebuilt after every Godot update.

**You do not need them.** If `build/templates/` is empty, clear the two `custom_template/release` lines in
`src/export_presets.cfg` and Godot uses the stock templates it downloads for you. The result is a bigger
executable and an identical game.

## Known issue

Godot 4.8-beta's Linux export template aborts during shutdown, so after saving, the dedicated server ends
itself at once instead of running the engine's teardown (`server_main.gd` `_end_process`). Saves complete
first, so no data is lost.
