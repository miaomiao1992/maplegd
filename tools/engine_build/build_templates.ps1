<#
.SYNOPSIS
Builds the trimmed export templates (Windows client, Linux server) for the Godot version the editor runs.

.DESCRIPTION
Reads the editor's exact engine commit and status (for example beta2), fetches that commit into the Godot source
folder, builds the Windows client template with client.py (SCons, Visual Studio) and the Linux server template with
server.py (Docker, Debian bookworm), and copies both into build\templates, where the export presets look for them.
Run it after every Godot update, before exporting (tools\export_game.ps1). The Windows build needs Python's
zstandard package (pip install zstandard) and Docker Desktop running for the server build.

.EXAMPLE
.\tools\engine_build\build_templates.ps1
.\tools\engine_build\build_templates.ps1 -ClientOnly
#>
param(
	# Only the Windows client template.
	[switch]$ClientOnly,
	# Only the Linux server template.
	[switch]$ServerOnly,
	# The Godot console executable whose engine version the templates must match.
	[string]$Godot = "$env:APPDATA\Godot\app_userdata\Godots\versions\Godot_v4_8-beta2_win64_exe\Godot_v4.8-beta2_win64_console.exe",
	# Where the Godot source is checked out.
	[string]$Source = (Join-Path (Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))) "godot-src")
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$templates = Join-Path $root "build\templates"

if (-not (Test-Path $Godot)) {
	throw "Godot not found at $Godot (pass -Godot <path to the console exe>)."
}

# The editor's exact commit and status (official builds set the status, such as "beta2", at build time).
$probe = Join-Path ([System.IO.Path]::GetTempPath()) "godot_version_probe.gd"
Set-Content -Path $probe -Encoding utf8 -Value @(
	"extends SceneTree",
	"func _init() -> void:",
	"`tvar info: Dictionary = Engine.get_version_info()",
	"`tprint(`"VERSION %s %s`" % [info.hash, info.status])",
	"`tquit()"
)
$line = (& $Godot --headless --script $probe 2>$null | Select-String "^VERSION ").Line
Remove-Item $probe
if (-not $line) {
	throw "Couldn't read the engine version from $Godot."
}
$commit, $status = $line.Split(" ")[1..2]
Write-Host "Engine commit $commit, status $status" -ForegroundColor Cyan
New-Item -ItemType Directory -Force $templates | Out-Null

if (-not $ServerOnly) {
	if (-not (Test-Path (Join-Path $Source ".git"))) {
		git init -q $Source
		git -C $Source remote add origin https://github.com/godotengine/godot.git
	}
	if ((git -C $Source rev-parse HEAD 2>$null) -ne $commit) {
		Write-Host "Fetching $commit into $Source" -ForegroundColor Cyan
		git -C $Source fetch -q --depth 1 origin $commit
		git -C $Source checkout -q FETCH_HEAD
	}
	Write-Host "Building the Windows client template" -ForegroundColor Cyan
	Push-Location $Source
	try {
		$env:GODOT_VERSION_STATUS = $status
		$env:BUILD_NAME = "src"
		# Platform defaults (d3d12) only yield to command-line options, not to the profile file.
		scons platform=windows arch=x86_64 target=template_release d3d12=no "profile=$PSScriptRoot\client.py" -j $env:NUMBER_OF_PROCESSORS
		if ($LASTEXITCODE -ne 0) {
			throw "The client template build failed (exit code $LASTEXITCODE)."
		}
	}
	finally {
		Remove-Item Env:GODOT_VERSION_STATUS, Env:BUILD_NAME -ErrorAction SilentlyContinue
		Pop-Location
	}
	foreach ($name in "godot.windows.template_release.x86_64.exe", "godot.windows.template_release.x86_64.console.exe") {
		Copy-Item (Join-Path $Source "bin\$name") $templates
	}
}

if (-not $ClientOnly) {
	Write-Host "Building the Linux server template in Docker" -ForegroundColor Cyan
	docker build -f (Join-Path $PSScriptRoot "server.Dockerfile") --build-arg GODOT_COMMIT=$commit `
		--build-arg GODOT_STATUS=$status -t maple-godot-server $PSScriptRoot
	if ($LASTEXITCODE -ne 0) {
		throw "The server template build failed (exit code $LASTEXITCODE)."
	}
	$container = docker create maple-godot-server
	try {
		docker cp "${container}:/godot/bin/godot.linuxbsd.template_release.x86_64" $templates
	}
	finally {
		docker rm $container | Out-Null
	}
}

Write-Host ""
Get-ChildItem $templates -File | Format-Table Name, @{ Label = "Size (MB)"; Expression = { [math]::Round($_.Length / 1MB, 1) } }, LastWriteTime -AutoSize
