<#
    deploy.ps1 - Deploy Wildly into the WoW: Forever AddOns folder.

    The repo keeps `## Version: @project-version@` because the CurseForge/BigWigs
    packager substitutes it at release time. The client would display that literal
    string, so the deployed copy gets `## Version: dev` instead. The repo copy is
    never modified.

    Wildly embeds two libraries side by side, which a release gets from
    .pkgmeta externals:
      - LibGlass-1.0, the glass material. Deployed by the LibGlass copy's
        own Tools\deploy.ps1, which checks the copy is complete and prints
        its commit. It runs FIRST: a refusal there leaves the deployed Wildly
        untouched.
      - LibGroupBuffs-1.0, copied into Wildly\Libs\LibGroupBuffs-1.0, exactly
        the files its XML lists. Nothing is written until every one of them
        has been found, and every texture it draws is in LibGlass.

    Which copies (#74): by default, each library at its .pkgmeta pin, a clean
    cached copy made by the shared Use-LibAt.ps1 (wow-dev-tools#131), never
    the sibling checkout, which another session may have left on any branch.
    A $env:LIBGLASS or $env:LIBGROUPBUFFS already set wins (Use-LibAt's
    -Lib LibGlass -PR <n> -Deploy, or a path set on purpose), and so does
    -LibGlass or -Library. If a pin can't be resolved (no network for one not
    cached yet), nothing is deployed.
    -SiblingLibs is the old way, for local library work: $env:LIBGLASS, else
    ..\LibGlass, and $env:LIBGROUPBUFFS, else ..\LibGroupBuffs. A copy that
    is not at its .pkgmeta pin is then a warning, not a refusal: trying a
    library change in game before the pin moves is legitimate.

    Usage:
        pwsh Tools/deploy.ps1
        pwsh Tools/deploy.ps1 -AddOnsPath "D:\...\_forever_\Interface\AddOns"
        pwsh Tools/deploy.ps1 -SiblingLibs
        pwsh Tools/deploy.ps1 -Library "D:\src\LibGroupBuffs" -LibGlass "D:\src\LibGlass"
#>

param(
    [string]$AddOnsPath = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns",
    [string]$Library = "",
    [string]$LibGlass = "",
    [string]$Lua = "C:\Program Files (x86)\Lua\5.1\lua.exe",
    # The libraries from $env:LIB* or the sibling checkouts, not the pins (#74).
    [switch]$SiblingLibs,
    # The shared tool that resolves the pins. Another path only to test the
    # deploy against another copy of it (or one that fails).
    [string]$LibAt = "C:\Projects\WoW\References\Tools\Use-LibAt.ps1"
)

$ErrorActionPreference = "Stop"

# Repo root = parent of this script's folder.
$RepoRoot = Split-Path -Parent $PSScriptRoot

if (-not (Test-Path $AddOnsPath)) {
    Write-Error "AddOns path not found: $AddOnsPath"
    exit 1
}
# Absolute and normalized from here on. The Family/ purge below cuts this path
# off each file's FullName, which is always absolute: with a relative path, or
# one holding "..", the cut landed elsewhere and the purge deleted the files
# just copied (#94). As LibGlass's deploy does it, so both write to the same
# folder: a drive root keeps its separator ("X:" alone means the current folder
# on X, Codex on #95), and Join-Path takes a trailing one.
$AddOnsPath = (Resolve-Path -LiteralPath $AddOnsPath).ProviderPath

# The libraries at their .pkgmeta pins (#74), before any library path is read.
# -PassThru sets no variable, so a second deploy in the same shell resolves its
# own pins; -KeepSet leaves a caller's $env:LIB* as it is. A failure stops the
# deploy: never a silent fall back to the siblings. Not asked when both paths
# were passed: nothing would read the answer.
#
# A path passed as -LibGlass or -Library is handed to Use-LibAt as a set
# variable, so -KeepSet keeps it and only the other library's pin is resolved:
# a deploy offline with one library passed and the other's pin cached must not
# stop on a pin nothing will read (Codex on #79). The variables are put back
# as they were afterwards, so a deploy run with & leaves the shell unchanged.
$pinned = $null
if (-not $SiblingLibs -and -not ($LibGlass -and $Library)) {
    if (-not (Test-Path -LiteralPath $LibAt)) { throw "Use-LibAt.ps1 not found at $LibAt (deploy -SiblingLibs for the sibling checkouts)" }
    Write-Host "Libraries at their .pkgmeta pins (-SiblingLibs for the sibling checkouts):" -ForegroundColor DarkGray
    $passed = @{}
    if ($LibGlass) { $passed.LIBGLASS = $LibGlass }
    if ($Library) { $passed.LIBGROUPBUFFS = $Library }
    $saved = @{}
    foreach ($name in $passed.Keys) {
        $saved[$name] = [Environment]::GetEnvironmentVariable($name)
        [Environment]::SetEnvironmentVariable($name, $passed[$name])
    }
    $global:LASTEXITCODE = 0
    try { $pinned = & $LibAt -Repo $RepoRoot -Pin -KeepSet -PassThru }
    catch { throw "the .pkgmeta pins could not be resolved, nothing was deployed: $($_.Exception.Message)" }
    finally {
        foreach ($name in $saved.Keys) { [Environment]::SetEnvironmentVariable($name, $saved[$name]) }
    }
    if ($LASTEXITCODE -ne 0 -or -not ($pinned -is [System.Collections.IDictionary])) {
        throw "the .pkgmeta pins could not be resolved (Use-LibAt.ps1 exit $LASTEXITCODE), nothing was deployed"
    }
}

# A library's folder: the parameter if passed, else the pinned copy, else (with
# -SiblingLibs) the variable or the sibling checkout.
function Get-LibRoot {
    param([string]$Param, [string]$EnvName, [string]$Sibling)
    if ($Param) { return $Param }
    if ($pinned) {
        $p = $pinned[$EnvName]
        if (-not $p) { throw "Use-LibAt.ps1 gave no copy for `$env:$EnvName, nothing was deployed" }
        return $p
    }
    $v = [Environment]::GetEnvironmentVariable($EnvName)
    if ($v) { return $v }
    return Join-Path (Split-Path -Parent $RepoRoot) $Sibling
}

# Every file the library needs in the addon folder - its XMLs and its Lua -
# from tests/libfiles.lua, the one reader of its XML that the test harness,
# run.ps1 and CI also use. It fails, naming the file, if anything listed is
# missing, so nothing is copied until the whole library has been found.
function Get-LibraryFiles {
    param([string]$Root, [string]$GlassRoot)
    if (-not (Test-Path $Lua)) {
        throw "Lua 5.1 not found at $Lua (pass -Lua <path>); deploy reads the library's file list with it."
    }
    $files = & $Lua (Join-Path $RepoRoot "tests\libfiles.lua") $Root ship $GlassRoot 2>&1
    if ($LASTEXITCODE -ne 0) {
        # Only a MISSING checkout gets the "clone it" advice, as in the test
        # harness. The reader also fails when LibGroupBuffs names a texture
        # the LibGlass checkout lacks, and sending someone with a good clone
        # off to re-clone it hides the one line that says what is wrong.
        $why = "$files"
        if ($why -match 'not found in') {
            $why += ". Clone https://github.com/Spotnick2/LibGroupBuffs next to this repository, or pass -Library."
        }
        throw $why
    }
    return @($files)
}

function Copy-AddonFile {
    param([string]$Source, [string]$Destination)

    if ($Source -like "*.toc") {
        # Substitute the packager token so the client shows something sane.
        (Get-Content -LiteralPath $Source -Raw) `
            -replace '## Version: @project-version@', '## Version: dev' |
            Set-Content -LiteralPath $Destination -NoNewline
    } else {
        Copy-Item -LiteralPath $Source -Destination $Destination -Force
    }
}

# Warn when a checkout is not at the ref .pkgmeta pins for it. The comparison
# is tests/pins.ps1, shared with tests/run.ps1.
. (Join-Path $RepoRoot "tests\pins.ps1")
function Test-Pin {
    param([string]$Name, [string]$Path, [string]$Root)
    $s = Get-PinState -Lua $Lua -RepoRoot $RepoRoot -Path $Path -Root $Root
    if (-not $s.Pin) {
        Write-Host "  (no $Name pin found in .pkgmeta)" -ForegroundColor Yellow
    } elseif (-not $s.AtPin) {
        Write-Host ("  WARNING: the $Name checkout at $Root ($($s.Revision)) is not at the .pkgmeta pin ($($s.Pin))" +
            "$(if ($s.Dirty) { ', or has uncommitted changes' }); a release ships the pin") -ForegroundColor Yellow
    }
    return $s
}

function Deploy-Wildly {
    $dest = Join-Path $AddOnsPath "Wildly"

    # Preflight: find the whole library before touching the AddOns folder, so a
    # missing checkout cannot leave half a deploy behind.
    $glassRoot = Get-LibRoot -Param $LibGlass -EnvName "LIBGLASS" -Sibling "LibGlass"
    if (-not (Test-Path -LiteralPath (Join-Path $glassRoot "Tools\deploy.ps1"))) {
        throw ("LibGlass checkout not found at $glassRoot. Clone https://github.com/Spotnick2/LibGlass " +
            "next to this repository, or set `$env:LIBGLASS / pass -LibGlass.")
    }
    $glassRoot = (Resolve-Path $glassRoot).Path
    $libRoot = Get-LibRoot -Param $Library -EnvName "LIBGROUPBUFFS" -Sibling "LibGroupBuffs"
    $libFiles = Get-LibraryFiles -Root $libRoot -GlassRoot $glassRoot
    $libRoot = (Resolve-Path $libRoot).Path
    $null = Test-Pin -Name "LibGlass" -Path "Libs/LibGlass-1.0" -Root $glassRoot
    # Its revision is printed with the copy below; pins.ps1 already asked git.
    $revision = (Test-Pin -Name "LibGroupBuffs" -Path "Libs/LibGroupBuffs-1.0" -Root $libRoot).Revision

    # Wildly's own files are what the TOC loads (#75): the root files and
    # Buffy's Family/ recipe, each at the path the TOC gives it. The library
    # lines are .xml and deploy below. Every listed file must exist before
    # anything is copied: a TOC naming a missing file would load half an addon.
    $addonFiles = @(Get-Content -LiteralPath (Join-Path $RepoRoot "Wildly.toc") |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ -and -not $_.StartsWith("#") -and $_ -like "*.lua" } |
        ForEach-Object { $_ -replace '\\', '/' })
    if ($addonFiles.Count -eq 0) { throw "Wildly.toc lists no Lua files; nothing was deployed" }
    foreach ($f in $addonFiles) {
        if ($f -like "Libs/*" -or $f -like "*..*" -or [System.IO.Path]::IsPathRooted($f)) {
            throw "Wildly.toc lists $f, which is not one of Wildly's own files; nothing was deployed"
        }
        if (-not (Test-Path -LiteralPath (Join-Path $RepoRoot $f) -PathType Leaf)) {
            throw "Wildly.toc lists $f, which is not in the repository; nothing was deployed"
        }
    }

    # LibGlass first, by its own deploy: a refusal there must leave the
    # deployed Wildly untouched.
    & pwsh -NoProfile -File (Join-Path $glassRoot "Tools\deploy.ps1") -Addon Wildly -AddOnsPath $AddOnsPath -Lua $Lua
    if ($LASTEXITCODE -ne 0) { throw "LibGlass deploy refused; Wildly was not touched" }

    Write-Host "Deploying Wildly -> $dest" -ForegroundColor Cyan
    if (-not (Test-Path $dest)) { New-Item -ItemType Directory -Path $dest | Out-Null }

    $files = @("Wildly.toc") + $addonFiles
    foreach ($f in $files) {
        $target = Join-Path $dest $f
        $dir = Split-Path -Parent $target
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Copy-AddonFile -Source (Join-Path $RepoRoot $f) -Destination $target
        Write-Host "  $f"
    }

    # Purge what the TOC no longer lists, so the client cannot find it: a root
    # file (a removed Lua file), and anything under Family/ that a re-export
    # dropped. Libs/ is the libraries', replaced whole below and by LibGlass.
    Get-ChildItem -LiteralPath $dest -File | Where-Object { $files -notcontains $_.Name } |
        ForEach-Object {
            Write-Host "  removing stale $($_.Name)" -ForegroundColor DarkYellow
            Remove-Item -LiteralPath $_.FullName -Force
        }
    $familyDest = Join-Path $dest "Family"
    if (Test-Path -LiteralPath $familyDest) {
        Get-ChildItem -LiteralPath $familyDest -File -Recurse |
            Where-Object { $files -notcontains ("Family/" + $_.FullName.Substring($familyDest.Length + 1).Replace('\', '/')) } |
            ForEach-Object {
                Write-Host "  removing stale Family/$($_.Name)" -ForegroundColor DarkYellow
                Remove-Item -LiteralPath $_.FullName -Force
            }
    }

    # The embedded library. The subtree is ours, so it is replaced whole: a file
    # the library no longer ships must not linger where the client can load it.
    $libDest = Join-Path $dest "Libs\LibGroupBuffs-1.0"
    if (Test-Path $libDest) { Remove-Item -LiteralPath $libDest -Recurse -Force }
    foreach ($f in $libFiles) {
        $target = Join-Path $libDest $f
        $dir = Split-Path -Parent $target
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Copy-Item -LiteralPath (Join-Path $libRoot $f) -Destination $target -Force
    }
    Write-Host "  Libs\LibGroupBuffs-1.0  ($($libFiles.Count) files from $libRoot @ $revision)"
}

# Every file in the deployed addon, the libraries' included, as Family/X.lua.
function Get-DeployedFiles {
    $dest = Join-Path $AddOnsPath "Wildly"
    if (-not (Test-Path -LiteralPath $dest)) { return }
    Get-ChildItem -LiteralPath $dest -File -Recurse |
        ForEach-Object { [System.IO.Path]::GetRelativePath($dest, $_.FullName).Replace('\', '/') }
}

$before = @(Get-DeployedFiles)
Deploy-Wildly
$added = @(Get-DeployedFiles | Where-Object { $before -notcontains $_ } | Sort-Object)

# A running client does not load a file that was not there when it started:
# /reload gives "Error loading" for it, though the file is fine (build 71542).
Write-Host ""
if ($added.Count -gt 0) {
    $names = ($added | Select-Object -First 5) -join ", "
    if ($added.Count -gt 5) { $names += " and $($added.Count - 5) more" }
    Write-Host "Done. This deploy added $($added.Count) file(s): $names" -ForegroundColor Yellow
    Write-Host "EXIT THE GAME FULLY and start it again: /reload does not load a new file." -ForegroundColor Yellow
    Write-Host "Then in game:  /console scriptErrors 1" -ForegroundColor Green
} else {
    Write-Host "Done. In game:  /console scriptErrors 1  then  /reload" -ForegroundColor Green
    Write-Host "(If an earlier deploy added files and the game has not been restarted since, restart it instead.)" -ForegroundColor DarkGray
}
Write-Host "Check the AddOn list: enabled AND not flagged out of date." -ForegroundColor Green
