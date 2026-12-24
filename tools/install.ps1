# Runs the tests, then copies Canteen into the game. Nothing is copied if a test fails.
param(
    [string]$Game = "${env:ProgramFiles(x86)}\World of Warcraft\_forever_",
    [string]$Lua = "lua"
)
$ErrorActionPreference = "Stop"
$addons = Join-Path $Game "Interface\AddOns"
if (-not (Test-Path $addons)) { throw "Can't find $addons. Use -Game to say where the game is." }

Push-Location (Split-Path $PSScriptRoot)
try {
    foreach ($class in "DRUID", "MAGE") {
        & $Lua tests/canteen.lua $class
        if ($LASTEXITCODE -ne 0) { throw "The $class tests failed, so nothing was copied." }
    }
    $to = Join-Path $addons "Canteen"
    New-Item -ItemType Directory -Force $to | Out-Null
    Copy-Item Canteen.lua, Canteen.toc, LICENSE.txt, Logo.tga $to
    "Copied to $to. Type /reload in the game."
} finally {
    Pop-Location
}
