<#
.SYNOPSIS
Exports the game client and the dedicated server, then rebuilds and restarts the server's Docker container.

.DESCRIPTION
Runs Godot's "Windows Client" and "Linux Server" export presets of the Godot project in src\, writing
build\client\Maple.GD.exe (+ .pck) and build\server\maplegd_server.x86_64 (+ .pck), then
"docker compose up -d --build server" in src\docker and shows the server's last log lines.
Each step stops the script when it fails. The export takes about 10 minutes (the client .pck is about 350 MB, as addons/compressed_export stores
the converted resources compressed; the server preset strips textures and sounds, so its .pck is about 75 MB).
Both presets use the trimmed engine templates in build\templates (about 32 MB client, 37 MB server): rebuild them
with tools\engine_build\build_templates.ps1 after every Godot update, before exporting.

.EXAMPLE
.\tools\export_game.ps1
.\tools\export_game.ps1 -ClientOnly
.\tools\export_game.ps1 -ServerOnly -NoDocker
#>
param(
	# Only the client (no server export, no Docker).
	[switch]$ClientOnly,
	# Only the server (and its container unless -NoDocker).
	[switch]$ServerOnly,
	# Skip rebuilding and restarting the server container.
	[switch]$NoDocker,
	# The Godot console executable (Godot 4.8-beta2 by default).
	[string]$Godot = "$env:APPDATA\Godot\app_userdata\Godots\versions\Godot_v4_8-beta2_win64_exe\Godot_v4.8-beta2_win64_console.exe"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$project = Join-Path $root "src"
$clientOut = Join-Path $root "build\client\Maple.GD.exe"
$serverOut = Join-Path $root "build\server\maplegd_server.x86_64"

if (-not (Test-Path $Godot)) {
	throw "Godot not found at $Godot (pass -Godot <path to the console exe>)."
}

function Export-Preset([string]$preset, [string]$out) {
	New-Item -ItemType Directory -Force (Split-Path -Parent $out) | Out-Null
	Write-Host "Exporting $preset -> $out" -ForegroundColor Cyan
	$started = Get-Date
	& $Godot --headless --path $project --export-release $preset $out
	if ($LASTEXITCODE -ne 0) {
		throw "The $preset export failed (exit code $LASTEXITCODE)."
	}
	$minutes = [math]::Round(((Get-Date) - $started).TotalMinutes, 1)
	Write-Host "$preset exported in $minutes min." -ForegroundColor Green
}

if (-not $ServerOnly) {
	Export-Preset "Windows Client" $clientOut
}
if (-not $ClientOnly) {
	Export-Preset "Linux Server" $serverOut
	if (-not $NoDocker) {
		Write-Host "Rebuilding and restarting the server container" -ForegroundColor Cyan
		Push-Location (Join-Path $project "docker")
		try {
			docker compose up -d --build server
			if ($LASTEXITCODE -ne 0) {
				throw "docker compose failed (exit code $LASTEXITCODE)."
			}
			Start-Sleep -Seconds 8
			docker compose logs --tail 6 server
		}
		finally {
			Pop-Location
		}
	}
}

Write-Host ""
Write-Host "Done." -ForegroundColor Green
Get-ChildItem (Join-Path $root "build\client"), (Join-Path $root "build\server") -File -ErrorAction SilentlyContinue |
	Where-Object { $_.Name -match "^(Maple\.GD|maplegd_server)" } |
	Format-Table Name, @{ Label = "Size (MB)"; Expression = { [math]::Round($_.Length / 1MB, 1) } }, LastWriteTime -AutoSize
