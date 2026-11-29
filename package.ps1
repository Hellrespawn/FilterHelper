$ErrorActionPreference = "Stop"

if (-not (Get-Command "7z" -ErrorAction SilentlyContinue)) {
    Write-Error "7-Zip (7z) not found on PATH. Install it from https://www.7-zip.org and ensure it is added to PATH."
    exit 1
}

$info = Get-Content -LiteralPath (Join-Path $PSScriptRoot "info.json") | ConvertFrom-Json
$name = $info.name
$version = $info.version
$folderName = "${name}_${version}"
$zipName = "${folderName}.zip"

$include = @(
    "info.json",
    "changelog.txt",
    "control.lua",
    "data.lua",
    "settings.lua",
    "src",
    "locale",
    "thumbnail.png"
)

# A unique staging directory avoids touching another mod's build or a parallel run.
$stagingRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("FilterHelper-package-" + [guid]::NewGuid().ToString("N"))
$staging = Join-Path $stagingRoot $folderName
New-Item -ItemType Directory -Path $staging | Out-Null

try {
    foreach ($item in $include) {
        $source = Join-Path $PSScriptRoot $item
        if (Test-Path -LiteralPath $source) {
            Copy-Item -LiteralPath $source -Destination $staging -Recurse
        }
    }

    $distDir = Join-Path $PSScriptRoot "dist"
    New-Item -ItemType Directory -Path $distDir -Force | Out-Null
    $zipPath = Join-Path $distDir $zipName
    if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }

    Push-Location $stagingRoot
    try {
        & "7z" a -tzip $zipPath $folderName | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "7-Zip failed with exit code $LASTEXITCODE" }
    } finally {
        Pop-Location
    }

    Write-Host "Created $zipName"
} finally {
    # Resolve and check the target before recursively removing temporary files.
    $resolvedStagingRoot = [System.IO.Path]::GetFullPath($stagingRoot)
    $tempRoot = [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath()).TrimEnd('\') + '\'
    if (-not $resolvedStagingRoot.StartsWith($tempRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Refusing to remove staging outside the temporary directory: $resolvedStagingRoot"
    }
    Remove-Item -LiteralPath $resolvedStagingRoot -Recurse -Force
}
