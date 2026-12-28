#requires -Version 5.1
# Offline contract checks. No key generation, downloads, builds or Git writes.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\KuberReleaseTools.ps1"
$root = Split-Path -Parent $PSScriptRoot
$script:checks = 0
function Confirm-KuberCheck([bool]$Ok, [string]$Label) {
    if (!$Ok) { throw "Failed $Label" }
    $script:checks++
}
function Assert-KuberReject([scriptblock]$Action, [string]$Label) {
    try { & $Action | Out-Null }
    catch { $script:checks++; return }
    throw "Expected rejection of $Label"
}
foreach ($file in (Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1')) {
    $errors = $null
    $null = [Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$null,[ref]$errors)
    Confirm-KuberCheck ($errors.Count -eq 0) $file.Name
}
$original = Get-KuberVersion "name: app
version: 1.2.3+12
environment:"
$new = Get-KuberVersion 'version: 1.2.4+13'
Confirm-KuberCheck ($original.Code -eq 12 -and $original.Name -ceq '1.2.3') 'version parser'
Assert-KuberReject { Get-KuberVersion 'version: 1.0.0+0' } 'zero build'
$hash = 'a' * 64
$previous = New-KuberManifest $original $hash 'Synthetic notes'
Assert-KuberVersion $original $null $true
Confirm-KuberCheck ($previous.apkUrl -ceq "$repository/releases/download/v1.2.3/kuber-signed.apk") 'tagged URL'
Assert-KuberVersion $new $previous $false
Assert-KuberReject { Assert-KuberVersion $new $previous $true } 'first release override'
Assert-KuberReject { Assert-KuberVersion $new $null $false } 'missing history'
Assert-KuberReject { Assert-KuberVersion $original $previous $false } 'reused version'
Assert-KuberReject { Assert-KuberVersion (Get-KuberVersion 'version: 1.3.0+11') $previous $false } 'lower build'
Assert-KuberReject { New-KuberManifest $new 'xxxx' 'Notes' } 'invalid digest'
Assert-KuberReject { New-KuberManifest $new $hash ' ' } 'empty notes'
Assert-KuberReject { New-KuberManifest $new $hash "hash $hash" } 'hash in notes'
$badging = "package: name='$packageId' versionCode='13' versionName='1.2.4' compileSdkVersion='36'"
$signer = "Signer #1 certificate SHA-256 digest: $hash"
Assert-KuberArtifact $badging $signer $new $hash
Assert-KuberReject { Assert-KuberArtifact $badging $signer $new ('b' * 64) } 'certificate change'
Assert-KuberReject { Assert-KuberArtifact $badging @($signer,$signer) $new $hash } 'multiple signers'
Assert-KuberReject { Assert-KuberArtifact $badging $signer $original $hash } 'APK version mismatch'
Assert-KuberReject { Assert-KuberArtifact $badging.Replace('.hackathon','') $signer $new $hash } 'wrong package'

$entry = @{id=123; tag_name='v1.2.3'; draft=$false; prerelease=$false
    assets=@(@{name='kuber-signed.apk'; browser_download_url=$previous.apkUrl; digest="sha256:$hash"})}
Assert-KuberReleaseIndex $entry @($entry) $previous
$script:checks++
Assert-KuberReject { Assert-KuberReleaseIndex $entry @() $previous } 'missing release index entry'
Assert-KuberReject { Assert-KuberReleaseIndex $entry @($entry,$entry) $previous } 'duplicate tag'
$entry.assets[0].digest = "sha256:$('b' * 64)"
Assert-KuberReject { Assert-KuberReleaseIndex $entry @($entry) $previous } 'published digest'

$testDir = Join-Path $root ('build\release-check-' + [guid]::NewGuid())
$null = [IO.Directory]::CreateDirectory($testDir)
function Get-KuberPublicAsset([string]$Url, [string]$Destination) {
    if ($Url -eq $manifestUrl) {
        if ($script:missing) { throw 'Synthetic HTTP 404' }
        $body = $previous | ConvertTo-Json
    } elseif ($Url.EndsWith('/releases/latest')) {
        $body = '{"tag_name":"v1.2.3"}'
    } else { $body = $script:index }
    [IO.File]::WriteAllText($Destination,$body)
}
try {
    $script:index = '[]'
    Confirm-KuberCheck ($null -eq (Get-KuberPrevious $testDir)) 'empty stable channel'
    $script:index = '[{"draft":false,"prerelease":true}]'
    Confirm-KuberCheck ($null -eq (Get-KuberPrevious $testDir)) 'prerelease only'
    $script:index = '[{"draft":false,"prerelease":false}]'
    $script:missing = $true
    Assert-KuberReject { Get-KuberPrevious $testDir } 'missing manifest on established channel'
    $script:missing = $false
    $existing = Get-KuberPrevious $testDir
    Confirm-KuberCheck ($existing.versionCode -eq 12) 'stable manifest'
    $previous.apkUrl = 'https://example.invalid/app.apk'
    Assert-KuberReject { Get-KuberPrevious $testDir } 'untrusted APK'
} finally {
    foreach ($name in @('release-index.json','previous.json','latest-release.json')) {
        [IO.File]::Delete((Join-Path $testDir $name))
    }
    [IO.Directory]::Delete($testDir)
}
Write-Host "Passed $script:checks offline release checks."
