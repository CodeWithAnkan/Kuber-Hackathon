# Shared by the release workflow and offline tests. No network or file writes on import.
$project = 'CodeWithAnkan/Kuber-Hackathon'
$repository = "https://github.com/$project"
$manifestUrl = "$repository/releases/latest/download/latest.json"
$packageId = 'com.kuberai.mobile.dev.hackathon'
$proxyUrl = 'https://kuber-assistant-gateway.onrender.com'

function Invoke-KuberCommand([string]$Program, [string[]]$Arguments) {
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Command failed ($LASTEXITCODE) $Program" }
}

function Get-KuberVersion([string]$Pubspec) {
    if ($Pubspec -cnotmatch '(?m)^version:\s+(\d+\.\d+\.\d+)\+([1-9]\d*)\s*$') {
        throw 'Expected a numeric major.minor.patch+build in pubspec.yaml.'
    }
    return [pscustomobject]@{Name=$Matches[1]; Code=[int]$Matches[2]}
}

function Assert-KuberVersion($Version, $Previous, [bool]$FirstRelease) {
    if ($null -eq $Previous) {
        if (-not $FirstRelease) { throw 'No previous stable release. Explicit -FirstRelease required.' }
        return
    }
    if ($FirstRelease) { throw 'A stable release exists. Do not use -FirstRelease.' }
    if ($Version.Code -le $Previous.versionCode -or [version]$Version.Name -le [version]$Previous.versionName) {
        throw 'Increase both the build code and release version with approval.'
    }
}

function Get-KuberChecksum([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function New-KuberManifest($Version, [string]$Checksum, [string]$Notes) {
    $value = [pscustomobject][ordered]@{
        versionName = $Version.Name
        versionCode = $Version.Code
        apkUrl = "$repository/releases/download/v$($Version.Name)/kuber-signed.apk"
        sha256 = $Checksum
        releaseNotes = $Notes.Trim()
    }
    Assert-KuberManifest $value
    return $value
}

function Assert-KuberManifest($Value) {
    if ($Value.versionName -isnot [string] -or $Value.versionName -cnotmatch '^\d+\.\d+\.\d+$' -or
        ($Value.versionCode -isnot [int] -and $Value.versionCode -isnot [long]) -or $Value.versionCode -lt 1 -or
        $Value.sha256 -isnot [string] -or $Value.sha256 -cnotmatch '^[0-9a-f]{64}$' -or
        $Value.apkUrl -cne "$repository/releases/download/v$($Value.versionName)/kuber-signed.apk" -or
        $Value.releaseNotes -isnot [string] -or [string]::IsNullOrWhiteSpace($Value.releaseNotes) -or
        $Value.releaseNotes -match '(?i)sk_[A-Za-z0-9_-]{10,}|password\s*=|access[_ -]?code\s*[:=]|[a-f0-9]{64}') {
        throw 'Invalid release manifest or sensitive-looking release notes.'
    }
    if (@($Value.PSObject.Properties.Name).Count -ne 5) { throw 'Unexpected release fields.' }
}

function Assert-KuberArtifact([string[]]$Badging, [string[]]$Certificates, $Version, [string]$Pin) {
    $package = @($Badging | Where-Object { $_ -cmatch '^package: ' })
    $cert = @($Certificates | Where-Object { $_ -match '^Signer #\d+ certificate SHA-256 digest:' })
    if ($package.Count -ne 1 -or -not $package[0].StartsWith("package: name='$packageId' versionCode='$($Version.Code)' versionName='$($Version.Name)'")) {
        throw 'Unexpected APK identity or version.'
    }
    if ($Pin -cnotmatch '^[a-f0-9]{64}$' -or $cert.Count -ne 1 -or
        $cert[0].Trim() -ine "Signer #1 certificate SHA-256 digest: $Pin") {
        throw 'APK signing certificate mismatch.'
    }
}

function Get-KuberPublicAsset([string]$Url, [string]$Destination) {
    $status = Invoke-KuberCommand 'curl.exe' @('-q','--silent','--show-error','--fail','--location','--proto','=https','--max-time','600','--output',$Destination,'--write-out','%{http_code}',$Url)
    if ($status -ne '200') { throw 'Public download did not return HTTP 200.' }
}

function Read-KuberManifest([string]$Path) {
    $result = [IO.File]::ReadAllText($Path) | ConvertFrom-Json
    Assert-KuberManifest $result
    return $result
}

function Assert-KuberReleaseIndex($Latest, $Index, $Manifest) {
    Assert-KuberManifest $Manifest
    $tag = "v$($Manifest.versionName)"
    $matching = @($Index | Where-Object { $_.tag_name -ceq $tag })
    if ($Latest.tag_name -cne $tag -or !$Latest.id -or $matching.Count -ne 1 -or
        $matching[0].id -ne $Latest.id) { throw 'Release index and latest tag disagree.' }
    foreach ($item in @($Latest, $matching[0])) {
        $files = @($item.assets | Where-Object { $_.name -ceq 'kuber-signed.apk' })
        if ($item.draft -ne $false -or $item.prerelease -ne $false -or $files.Count -ne 1 -or
            $files[0].browser_download_url -cne $Manifest.apkUrl -or
            $files[0].digest -cne "sha256:$($Manifest.sha256)") {
            throw 'Public release identity or APK digest mismatch.'
        }
    }
}

function Get-KuberPrevious([string]$Directory) {
    # Only a successful public API response with no stable releases means first release.
    # A missing manifest, network failure, rate limit or private repository must fail closed.
    $page = 1
    do {
        $file = Join-Path $Directory 'release-index.json'
        Get-KuberPublicAsset "https://api.github.com/repos/$project/releases?per_page=100&page=$page" $file
        $json = [IO.File]::ReadAllText($file).Trim()
        if (-not $json.StartsWith('[')) { throw 'Invalid GitHub release index.' }
        $items = ConvertFrom-Json -InputObject $json
        if ($null -eq $items -or $items.Count -eq 0) { break }
        $stable = @($items | Where-Object { -not $_.draft -and -not $_.prerelease })
        if ($stable.Count -gt 0) {
            $path = Join-Path $Directory 'previous.json'
            Get-KuberPublicAsset $manifestUrl $path
            $previous = Read-KuberManifest $path
            $latestFile = Join-Path $Directory 'latest-release.json'
            Get-KuberPublicAsset "https://api.github.com/repos/$project/releases/latest" $latestFile
            $latest = [IO.File]::ReadAllText($latestFile) | ConvertFrom-Json
            if ($latest.tag_name -cne "v$($previous.versionName)") { throw 'Latest stable tag does not match public manifest.' }
            return $previous
        }
        $page++
    } while ($items.Count -eq 100)
    return $null
}
