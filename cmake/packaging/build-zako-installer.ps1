param(
    [string]$RepositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path,
    [string]$OutputDirectory = (Join-Path $PSScriptRoot "..\..\build\zako-package")
)
$ErrorActionPreference = "Stop"

$stage = Join-Path $OutputDirectory "stage"
$driver = Join-Path $stage "scripts\vmouse\driver"
$tools = Join-Path $stage "tools"
$extract = Join-Path $OutputDirectory "nefcon-extracted"
$nefconZip = Join-Path $OutputDirectory "nefcon_v1.18.74.zip"
$builtInstaller = Join-Path $PSScriptRoot "Zako-Virtual-Mouse-Setup.exe"
$outputInstaller = Join-Path $OutputDirectory "Zako-Virtual-Mouse-Setup.exe"

# Build from a clean staging area so repeated builds cannot package stale files.
foreach ($path in @($stage, $extract, $nefconZip, $builtInstaller, $outputInstaller)) {
    if (Test-Path -LiteralPath $path) {
        Remove-Item -LiteralPath $path -Recurse -Force
    }
}
New-Item -ItemType Directory -Force -Path $driver, $tools | Out-Null

$release = "https://github.com/AlkaidLab/zako-vmouse-release/releases/download/v1.3.2"
$assets = @{
    "ZakoVirtualMouse.cat" = "9e2118bc24f3d4d4382197d81a02c0924e85c7546385c8d678a4b5c025d2543c"
    "ZakoVirtualMouse.cer" = "5345f6ee35a9907c84e96e5f4575e8950a498513b35685f1811185f8b44868b7"
    "ZakoVirtualMouse.dll" = "d85afe625e100e1d702737e153ad995a8cce21d5f264170d13781fb392e98ce4"
    "ZakoVirtualMouse.inf" = "0c42096ad1321ac6bc1c8b398ac3f6c3df990b1d7c4cccd9da3c1ec2c54e7fbd"
}
foreach ($asset in $assets.GetEnumerator()) {
    $destination = Join-Path $driver $asset.Key
    Invoke-WebRequest -Uri "$release/$($asset.Key)" -OutFile $destination
    $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $destination).Hash.ToLowerInvariant()
    if ($actual -ne $asset.Value) { throw "SHA-256 mismatch for $($asset.Key): $actual" }
}

Invoke-WebRequest -Uri "https://github.com/nefarius/nefcon/releases/download/v1.18.74/nefcon_v1.18.74.zip" -OutFile $nefconZip
$nefconHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $nefconZip).Hash.ToLowerInvariant()
if ($nefconHash -ne "625abcdea9e84577d094ab65a8542c9977eb50f2371d216961af01cf4901f172") {
    throw "SHA-256 mismatch for nefcon archive: $nefconHash"
}
Expand-Archive -LiteralPath $nefconZip -DestinationPath $extract -Force
$nefcon = Get-ChildItem -LiteralPath $extract -Recurse -Filter "nefconw.exe" |
    Where-Object { $_.FullName -match '[\\/]x64[\\/]nefconw\.exe$' } |
    Select-Object -First 1
if (-not $nefcon) { throw "Pinned nefcon archive did not contain x64\nefconw.exe" }
Copy-Item -LiteralPath $nefcon.FullName -Destination (Join-Path $tools "nefconw.exe") -Force

$vmouseSource = Join-Path $RepositoryRoot "src_assets\windows\misc\vmouse"
Copy-Item -LiteralPath (Join-Path $vmouseSource "install-vmouse.bat") -Destination (Join-Path $stage "scripts\vmouse\install-vmouse.bat") -Force
Copy-Item -LiteralPath (Join-Path $vmouseSource "uninstall-vmouse.bat") -Destination (Join-Path $stage "scripts\vmouse\uninstall-vmouse.bat") -Force

$nsi = Join-Path $RepositoryRoot "cmake\packaging\zako_nsis.nsi"
Push-Location $OutputDirectory
try {
    & makensis "/DZAKO_STAGE=$stage" $nsi
    if ($LASTEXITCODE -ne 0) { throw "makensis failed with exit code $LASTEXITCODE" }
} finally {
    Pop-Location
}

# NSIS resolves OutFile relative to the .nsi script directory, not the working directory.
if (-not (Test-Path -LiteralPath $builtInstaller -PathType Leaf)) {
    throw "NSIS reported success but the installer was not found at $builtInstaller"
}
Move-Item -LiteralPath $builtInstaller -Destination $outputInstaller -Force
if (-not (Test-Path -LiteralPath $outputInstaller -PathType Leaf)) {
    throw "Standalone Zako installer was not placed in $outputInstaller"
}
Write-Host "Created standalone Zako installer at $outputInstaller"
