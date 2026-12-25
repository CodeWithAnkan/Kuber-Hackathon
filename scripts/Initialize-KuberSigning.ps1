#requires -Version 5.1
[CmdletBinding(SupportsShouldProcess)]
param()
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$android = Join-Path $root 'mobile\android'
$store = Join-Path $android 'kuber-hackathon-release.jks'
$properties = Join-Path $android 'key.properties'
$pin = Join-Path $android 'kuber-hackathon-release.sha256'
$aliasName = 'kuber-hackathon'
$keytool = (Get-Command keytool.exe -ErrorAction Stop).Source
foreach ($path in @($store, $properties, $pin)) {
    if (Test-Path -LiteralPath $path) { throw 'Signing configuration already exists. Restore from backup instead of generating another key.' }
}
foreach ($path in @($store, $properties)) {
    git -C $root check-ignore -q -- $path
    if ($LASTEXITCODE -ne 0) { throw 'Private signing files must be ignored and untracked.' }
}
if (-not $PSCmdlet.ShouldProcess($store, 'Generate the permanent Kuber Hackathon signing identity')) { return }
if ((Read-Host 'Only for the first release. Type CREATE to generate the permanent signing key') -cne 'CREATE') { return }

function Protect-KuberFile([string]$Path) {
    $acl = Get-Acl -LiteralPath $Path
    $acl.SetAccessRuleProtection($true, $false)
    $owner = [Security.Principal.WindowsIdentity]::GetCurrent().User
    $acl.SetAccessRule([Security.AccessControl.FileSystemAccessRule]::new($owner, 'FullControl', 'Allow'))
    Set-Acl -LiteralPath $Path -AclObject $acl
}
function Read-KuberPassword([string]$Label) {
    $secret = Read-Host $Label -AsSecureString
    try { return [Net.NetworkCredential]::new('', $secret).Password }
    finally { $secret.Dispose() }
}

$cert = Join-Path $android ('release-' + [guid]::NewGuid() + '.der')
try {
    $password = Read-KuberPassword 'Signing password (at least 20 printable ASCII characters without spaces)'
    if ($password -cnotmatch '^[!-~]{20,128}$' -or $password -cne (Read-KuberPassword 'Confirm password')) {
        throw 'Invalid or mismatched passwords.'
    }
    # JKS uses the same strong password for the store and its private key.
    $env:KUBER_LOCAL_KEYTOOL_SECRET = $password
    & $keytool -genkeypair -keystore $store -alias $aliasName -storetype JKS -keyalg RSA -keysize 3072 -validity 11000 -sigalg SHA256withRSA -dname 'CN=Kuber Hackathon' -storepass:env KUBER_LOCAL_KEYTOOL_SECRET -keypass:env KUBER_LOCAL_KEYTOOL_SECRET
    if ($LASTEXITCODE -ne 0) { throw 'Key generation failed. Inspect local files before retrying.' }
    Protect-KuberFile $store
    & $keytool -exportcert -alias $aliasName -keystore $store -storetype JKS -storepass:env KUBER_LOCAL_KEYTOOL_SECRET -file $cert
    if ($LASTEXITCODE -ne 0) { throw 'Certificate export failed. Preserve the keystore.' }
    $fingerprint = (Get-FileHash -LiteralPath $cert -Algorithm SHA256).Hash.ToLowerInvariant()
    [IO.File]::WriteAllText($pin, $fingerprint, [Text.Encoding]::ASCII)
    [IO.File]::Open($properties, 'CreateNew').Dispose()
    Protect-KuberFile $properties
    $escaped = $password.Replace('\', '\\')
    [IO.File]::WriteAllLines($properties, [string[]]@(
        'storeFile=../kuber-hackathon-release.jks'
        "keyAlias=$aliasName"
        "storePassword=$escaped"
        "keyPassword=$escaped"
    ), [Text.Encoding]::ASCII)
    Write-Host "Signing certificate SHA-256 $fingerprint"
    Write-Host 'Back up the keystore and password separately before building.'
} finally {
    $env:KUBER_LOCAL_KEYTOOL_SECRET = $null
    $password = $escaped = $null
    if (Test-Path -LiteralPath $cert) { [IO.File]::Delete($cert) }
}
