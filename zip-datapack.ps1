param(
    [string]$Pack,
    [string]$Version,
    [string]$OutDir,
    [switch]$All
)

if (-not $OutDir) { $OutDir = Join-Path $PSScriptRoot "Releases" }

$formatToMc = @{
    "121" = "26.3"
    "107" = "26.2"
    "101" = "26.1"
    "94"  = "1.21.11"
    "88"  = "1.21.10"
    "81"  = "1.21.8"
    "80"  = "1.21.7"
    "71"  = "1.21.5"
    "61"  = "1.21.4"
    "57"  = "1.21.3"
    "48"  = "1.21.1"
    "41"  = "1.20.6"
    "26"  = "1.20.4"
    "18"  = "1.20.2"
    "15"  = "1.20.1"
}

function Get-McVersion($mcmetaPath, $overrideVersion) {
    if ($overrideVersion) { return $overrideVersion }
    $json = Get-Content $mcmetaPath -Raw | ConvertFrom-Json
    $p = $json.pack
    $major = $null
    if ($null -ne $p.max_format) {
        if ($p.max_format -is [System.Array]) { $major = [string]$p.max_format[0] }
        else { $major = [string]$p.max_format }
    } elseif ($null -ne $p.supported_formats) {
        if ($p.supported_formats -is [System.Array]) { $major = [string]$p.supported_formats[-1] }
        elseif ($null -ne $p.supported_formats.max_inclusive) { $major = [string]$p.supported_formats.max_inclusive }
    } elseif ($null -ne $p.pack_format) {
        $major = [string]$p.pack_format
    }
    if ($major -and $formatToMc.ContainsKey($major)) { return $formatToMc[$major] }
    if ($major) { return "pf$major" }
    return "unknown"
}

function Build-PackZip($packDir, $outDir, $overrideVersion, $packName) {
    $mcmeta = Join-Path $packDir "pack.mcmeta"
    if (Test-Path $mcmeta) {
        $name = if ($packName) { $packName } else { Split-Path $packDir -Leaf }
        $ver = Get-McVersion $mcmeta $overrideVersion
        New-Item -ItemType Directory -Force -Path $outDir | Out-Null
        $zipPath = Join-Path $outDir "$name-$ver.zip"
        if (Test-Path $zipPath) { Remove-Item -Force $zipPath }
        Add-Type -AssemblyName System.IO.Compression
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
        $baseLen = $packDir.TrimEnd('\', '/').Length + 1
        Get-ChildItem -Path $packDir -Recurse -File | ForEach-Object {
            $entryName = $_.FullName.Substring($baseLen).Replace('\', '/')
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $_.FullName, $entryName, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
        }
        $zip.Dispose()
        Write-Output "Created $zipPath"
        return
    }
    $parentName = Split-Path $packDir -Leaf
    Get-ChildItem -Path $packDir -Directory | ForEach-Object {
        $subMcmeta = Join-Path $_.FullName "pack.mcmeta"
        if (Test-Path $subMcmeta) {
            Build-PackZip $_.FullName $outDir $overrideVersion $parentName
        }
    }
}

if ($All) {
    Get-ChildItem -Path $PSScriptRoot -Directory | ForEach-Object {
        if ($_.Name -notin @(".git", ".vscode", "Releases")) {
            Build-PackZip $_.FullName $OutDir $Version
        }
    }
} elseif ($Pack) {
    $target = if ([System.IO.Path]::IsPathRooted($Pack)) { $Pack } else { Join-Path $PSScriptRoot $Pack }
    Build-PackZip $target $OutDir $Version
} else {
    Write-Error "Specify -Pack <FolderName> or -All"
    exit 1
}
