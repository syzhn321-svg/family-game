param(
    [string]$OutPath = ""
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Split-Path -Parent $scriptDir
if ([string]::IsNullOrWhiteSpace($OutPath)) {
    $OutPath = Join-Path $repoRoot "builds\FamilyLauncher.exe"
}

$outDir = Split-Path -Parent $OutPath
if (-not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
}

$csc = Get-ChildItem "C:\Windows\Microsoft.NET\Framework64\v4.0*\csc.exe" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
if (-not $csc) {
    throw "Could not find .NET Framework 4.x csc.exe compiler."
}

$fxDir = Split-Path -Parent $csc
$refs = @(
    "System.Windows.Forms.dll",
    "System.Drawing.dll",
    "System.IO.Compression.dll",
    "System.IO.Compression.FileSystem.dll",
    "System.Web.Extensions.dll"
)

$refArgs = @()
foreach ($r in $refs) {
    $fullRef = Join-Path $fxDir $r
    if (-not (Test-Path $fullRef)) {
        throw "Missing required .NET Framework assembly: $fullRef"
    }
    $refArgs += "/reference:`"$fullRef`""
}

$srcFile = Join-Path $scriptDir "FamilyLauncher.cs"
$manifestFile = Join-Path $scriptDir "FamilyLauncher.manifest"
$iconFile = Join-Path $repoRoot "assets\branding\family_icon.ico"
$argsList = @(
    "/nologo",
    "/target:winexe",
    "/optimize+",
    "/platform:anycpu",
    "/out:`"$OutPath`""
)
if (Test-Path $iconFile) {
    $argsList += "/win32icon:`"$iconFile`""
}
if (Test-Path $manifestFile) {
    $argsList += "/win32manifest:`"$manifestFile`""
}
$argsList += $refArgs + @("`"$srcFile`"")

Write-Host "Compiling $srcFile -> $OutPath using $csc"
$proc = Start-Process -FilePath $csc -ArgumentList $argsList -Wait -PassThru -NoNewWindow
if ($proc.ExitCode -ne 0) {
    throw "csc.exe compilation failed with exit code $($proc.ExitCode)"
}

$item = Get-Item $OutPath
Write-Host ("Built {0} ({1:N0} bytes, {2:N2} KB)" -f $item.FullName, $item.Length, ($item.Length / 1KB))
