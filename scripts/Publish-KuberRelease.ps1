#requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory,ParameterSetName='Prepare')][switch]$Prepare,
    [Parameter(Mandatory,ParameterSetName='Verify')][switch]$Verify,
    [Parameter(Mandatory,ParameterSetName='Publish')][switch]$Publish,
    [Parameter(Mandatory,ParameterSetName='Public')][switch]$VerifyPublished,
    [Parameter(ParameterSetName='Prepare')][switch]$Candidate,
    [Parameter(Mandatory,ParameterSetName='Prepare')][string]$Notes,
    [Parameter(ParameterSetName='Prepare')][Parameter(ParameterSetName='Publish')][switch]$FirstRelease
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\KuberReleaseTools.ps1"
$root = Split-Path -Parent $PSScriptRoot
$mobile = Join-Path $root 'mobile'
$android = Join-Path $mobile 'android'
$pinFile = Join-Path $android 'kuber-hackathon-release.sha256'
$store = Join-Path $android 'kuber-hackathon-release.jks'
$props = Join-Path $android 'key.properties'
$version = Get-KuberVersion ([IO.File]::ReadAllText("$mobile\pubspec.yaml"))
$tag = "v$($version.Name)"
$out = Join-Path $root "build\releases\$tag"
$apk = Join-Path $out 'kuber-signed.apk'
$manifest = Join-Path $out 'latest.json'
$metadata = Join-Path $out 'local-build.json'
$notesFile = Join-Path $out 'notes.txt'
$utf8 = [Text.UTF8Encoding]::new($false)

function Get-KuberGit([string[]]$Arguments) {
    Invoke-KuberCommand 'git' (@('-C',$root) + $Arguments)
}
function Assert-KuberTree {
    $dirty = Get-KuberGit @('status','--porcelain','--untracked-files=normal')
    if ($dirty -and -not $Candidate -and ($Prepare -or $Publish)) {
        throw 'A clean working tree is required. Use -Prepare -Candidate only for unpublished local testing.'
    }
}
function Test-KuberApk([string]$Path) {
    $signature = Invoke-KuberCommand $signer @('verify','--verbose','--print-certs',$Path)
    $badging = Invoke-KuberCommand $aapt @('dump','badging',$Path)
    Assert-KuberArtifact $badging $signature $version $pin
}
function Assert-KuberLocalAssets {
    Test-KuberApk $apk
    $saved = Read-KuberManifest $manifest
    if ($saved.versionName -cne $version.Name -or $saved.versionCode -ne $version.Code -or
        $saved.sha256 -cne (Get-KuberChecksum $apk) -or $saved.releaseNotes -cne [IO.File]::ReadAllText($notesFile)) {
        throw 'Manifest, notes, or signed APK changed. Prepare again.'
    }
    Write-Host "$packageId $tag build $($version.Code)"
    Write-Host "Certificate SHA-256 $pin"
    Write-Host "APK SHA-256 $($saved.sha256)"
    Write-Host "Assets in $out"
}
function Assert-KuberPublicAssets {
    $remoteJson = Join-Path $out 'public-manifest.json'
    $remoteApk = Join-Path $out 'public-download.apk'
    foreach ($url in @($manifestUrl,"$repository/releases/download/$tag/latest.json")) {
        Get-KuberPublicAsset $url $remoteJson
        if ((Get-KuberChecksum $remoteJson) -cne (Get-KuberChecksum $manifest)) {
            throw 'Public manifest differs from prepared bytes.'
        }
    }
    $published = Read-KuberManifest $remoteJson
    Get-KuberPublicAsset $published.apkUrl $remoteApk
    if ((Get-KuberChecksum $remoteApk) -cne $published.sha256) { throw 'Public APK checksum mismatch.' }
    Test-KuberApk $remoteApk
    $latestFile = Join-Path $out 'latest-release.json'
    $indexFile = Join-Path $out 'release-index.json'
    Get-KuberPublicAsset "https://api.github.com/repos/$project/releases/latest" $latestFile
    Get-KuberPublicAsset "https://api.github.com/repos/$project/releases?per_page=100&page=1" $indexFile
    Assert-KuberReleaseIndex ([IO.File]::ReadAllText($latestFile) | ConvertFrom-Json) `
        ([IO.File]::ReadAllText($indexFile) | ConvertFrom-Json) $published
    Write-Host 'Public manifest and signed APK verified. Test installation separately.'
}

$branch = Get-KuberGit @('branch','--show-current')
if ($branch -cnotin @('feature/sarvam-ai-integration-ankan','main') -or
    (Get-KuberGit @('remote','get-url','origin')) -cne "$repository.git") {
    throw 'Unexpected branch or repository.'
}
$head = Get-KuberGit @('rev-parse','HEAD')
Assert-KuberTree
foreach ($private in @($store,$props)) {
    Get-KuberGit @('check-ignore','-q','--',$private)
}
if ($Prepare) {
    foreach ($tool in @('flutter.bat','npm.cmd','node.exe','java.exe','keytool.exe','curl.exe')) {
        $null = Get-Command $tool -ErrorAction Stop
    }
    if (!(Test-Path -LiteralPath $props) -or !(Test-Path -LiteralPath $store)) {
        throw 'Private signing configuration missing. Obtain signing approval first.'
    }
    $lines = [IO.File]::ReadAllLines($props)
    if ($lines.Count -ne 4 -or $lines -cnotcontains 'storeFile=../kuber-hackathon-release.jks' -or
        $lines -cnotcontains 'keyAlias=kuber-hackathon' -or
        !($lines -cmatch '^storePassword=.+$') -or !($lines -cmatch '^keyPassword=.+$')) {
        throw 'Check local Android signing properties.'
    }
    $lines = $null
}
if (!(Test-Path -LiteralPath $pinFile)) { throw 'Missing trusted signing certificate fingerprint.' }
$pin = [IO.File]::ReadAllText($pinFile).Trim()
if ($pin -cnotmatch '^[a-f0-9]{64}$') { throw 'Invalid signing certificate fingerprint.' }
$sdk = $env:ANDROID_HOME
if (!$sdk) { $sdk = $env:ANDROID_SDK_ROOT }
if (!$sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
$tools = Get-ChildItem "$sdk\build-tools" -Directory | Where-Object {
    $_.Name -match '^\d+\.\d+\.\d+$' -and (Test-Path "$($_.FullName)\apksigner.bat") -and (Test-Path "$($_.FullName)\aapt.exe")
} | Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
if (!$tools) { throw 'Android SDK build tools missing.' }
$signer = Join-Path $tools.FullName 'apksigner.bat'
$aapt = Join-Path $tools.FullName 'aapt.exe'
if ($Prepare -or $Publish) {
    $null = [IO.Directory]::CreateDirectory($out)
    Assert-KuberVersion $version (Get-KuberPrevious $out) $FirstRelease.IsPresent
}
if ($Prepare) {
    if ([string]::IsNullOrWhiteSpace($Notes)) { throw 'Provide user-facing release notes.' }
    $flags = @("--dart-define=UPDATE_CHECK_URL=$manifestUrl",'--dart-define=KUBER_AI_ENABLED=true',"--dart-define=AI_PROXY_URL=$proxyUrl")
    Push-Location "$root\proxy"
    try {
        Invoke-KuberCommand 'npm.cmd' @('run','typecheck')
        Invoke-KuberCommand 'npm.cmd' @('test')
    } finally { Pop-Location }
    Push-Location $mobile
    try {
        Invoke-KuberCommand 'flutter.bat' @('pub','get','--enforce-lockfile')
        Invoke-KuberCommand 'flutter.bat' @('analyze','--no-pub','lib','test')
        Invoke-KuberCommand 'flutter.bat' (@('test','--no-pub','--concurrency=2','--reporter','expanded') + $flags)
        Invoke-KuberCommand 'flutter.bat' (@('build','apk','--release','--no-pub') + $flags)
    } finally { Pop-Location }
    Assert-KuberTree
    $built = Join-Path $mobile 'build\app\outputs\flutter-apk\app-release.apk'
    Test-KuberApk $built
    $release = New-KuberManifest $version (Get-KuberChecksum $built) $Notes
    Copy-Item -LiteralPath $built -Destination $apk -Force
    [IO.File]::WriteAllText($manifest, ($release | ConvertTo-Json), $utf8)
    [IO.File]::WriteAllText($notesFile, $release.releaseNotes, $utf8)
    $record = @{head=$head; candidate=$Candidate.IsPresent; manifest=(Get-KuberChecksum $manifest)}
    [IO.File]::WriteAllText($metadata, ($record | ConvertTo-Json), $utf8)
}
Assert-KuberLocalAssets
if ($Publish) {
    $record = [IO.File]::ReadAllText($metadata) | ConvertFrom-Json
    if ($record.candidate -ne $false -or $record.head -cne $head -or $record.manifest -cne (Get-KuberChecksum $manifest)) {
        throw 'Prepare from this clean commit without -Candidate before publishing.'
    }
    $remote = Get-KuberGit @('ls-remote','--exit-code','origin','refs/heads/main')
    $target = ($remote -split '\s+')[0]
    if ($target -cnotmatch '^[0-9a-f]{40}$') { throw 'Cannot verify remote main.' }
    # Require a locally inspectable main commit containing exactly the reviewed product sources.
    # The public tree omits design previews and uses a self-contained Cowork test.
    # Keep every packaged input, dependency and gateway source in the comparison.
    $reviewOnly = @('mobile/assets/README.txt','mobile/assets/preview-circle.png',
        'mobile/assets/preview-rounded-square.png','mobile/assets/splash-preview.svg',
        'mobile/test/assistant/savings_companion_test.dart')
    foreach ($size in @(24,32,48)) {
        $reviewOnly += "mobile/assets/test-circle-$size.png","mobile/assets/test-rounded-square-$size.png"
    }
    $exclude = @($reviewOnly | ForEach-Object { ":(exclude,literal)$_" })
    Get-KuberGit (@('diff','--exit-code','--quiet',$target,$head,'--','mobile','proxy','scripts',':(exclude,glob)**/*.md') + $exclude)
    Write-Host "Release $project $tag at main $target"
    Write-Host ([IO.File]::ReadAllText($notesFile))
    if (Get-KuberGit @('ls-remote','origin',"refs/tags/$tag")) { throw 'Tag already exists. Inspect the release manually.' }
    if (!(Get-Command gh.exe -ErrorAction SilentlyContinue)) {
        Write-Host 'GitHub CLI unavailable. Use the documented manual release steps after separate approval.'
        return
    }
    if ((Read-Host "Type PUBLISH $tag to create the public tag and stable release") -cne "PUBLISH $tag") { return }
    Assert-KuberTree
    Assert-KuberLocalAssets
    if ((Get-KuberGit @('rev-parse','HEAD')) -cne $head -or (Get-KuberChecksum $manifest) -cne $record.manifest) {
        throw 'Sources or assets changed during confirmation.'
    }
    Invoke-KuberCommand 'gh.exe' @('release','create',$tag,'--repo',$project,'--target',$target,'--latest','--title',"Kuber $($version.Name)",'--notes-file',$notesFile,$apk,$manifest)
}
if ($Publish -or $VerifyPublished) { Assert-KuberPublicAssets }
