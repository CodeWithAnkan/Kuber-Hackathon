# Kuber Hackathon Android releases

The Android package is `com.kuberai.mobile.dev.hackathon`. Keep this package and the same private signing key for every in-place update. The original Kuber app is a different installation. The previous release is `0.5.1+14`. Kuber `0.6.0+15` uses the same signing identity.

The [permanent manifest URL](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json) must return the current stable version. The two GitHub API snapshots `latest-release.json` and `release-index.json` are refreshed locally by public verification. Only the APK and latest.json are distribution assets.

## Prerequisites and safe checks

Use Windows PowerShell 5.1 from the independent repository. Install the project's Flutter and Android SDK, Git, JDK with keytool, Node 22.20 or newer, npm and curl. GitHub CLI is optional. The release script selects the newest stable build-tools directory containing aapt and apksigner under ANDROID_HOME, ANDROID_SDK_ROOT or the standard local SDK directory. Restore locked dependencies when setting up a new checkout.

```powershell
Set-Location C:\Users\KIIT0001\Kuber-Hackathon
git status --short --branch
git remote get-url origin
git check-ignore -v mobile/android/key.properties mobile/android/kuber-hackathon-release.jks
.\scripts\Test-KuberRelease.ps1
.\scripts\Initialize-KuberSigning.ps1 -WhatIf
```

Run `npm.cmd ci` from `proxy` on a fresh checkout. Restore Flutter dependencies with `flutter pub get --enforce-lockfile` from `mobile`. The signing dry run is only for a machine without a signing configuration. The tests use synthetic data and never create keys, tags or assets.

## Historical first-time setup

For existing Kuber releases, reuse the protected keystore and check its certificate against the previous published APK. Never run the initializer for an update.

Only after explicit approval to create the first key, run locally in a private non-recorded terminal.

```powershell
.\scripts\Initialize-KuberSigning.ps1
```

Type `CREATE` only when ready. Enter and confirm a password-manager-generated password of 20–128 printable ASCII characters without spaces. The script uses that one password for the JKS and private key. It passes it to keytool through a temporary process environment variable and clears the variable on exit. Keep secrets out of command arguments, transcripts, chat and source control.

| Path under `mobile/android` | Purpose |
| --- | --- |
| `kuber-hackathon-release.jks` | Private RSA 3072-bit key, alias `kuber-hackathon`, validity 11,000 days |
| `key.properties` | Private Gradle configuration containing plaintext passwords. Limit access to your Windows account |
| `kuber-hackathon-release.sha256` | Public certificate fingerprint derived from the DER certificate. Review and retain it independently as the signing identity for future releases |

The existing release Gradle configuration reads `key.properties` and resolves `storeFile=../kuber-hackathon-release.jks` relative to the app module. No debug signing fallback is used. The initializer refuses to overwrite existing files. If interrupted, keep every generated key and investigate before proceeding.

**Recovery.** Maintain two encrypted copies of the JKS on independent media and a separate password manager record with alias, password and configuration. Back up the protected properties file encrypted or reconstruct it privately. Record the public fingerprint outside the repository. On a replacement machine, restore those same files and restrict their Windows permissions. Compare the certificate against the independent fingerprint and last published APK before distributing anything. A lost private key can prevent upgrades. A debug-signed installation may also conflict with the release key. Never uninstall a user's app as an update workaround.

## Local build

Update `mobile/pubspec.yaml` only after version approval. Compare the Android build number against every previously distributed compatible APK. The script requires the exact GitHub HTTPS origin, the feature branch or main and a clean tree. With explicit `-Candidate` it can build uncommitted work for local testing only. It refuses to publish that candidate. Repeat preparation without `-Candidate` from an approved clean commit before publication.

```powershell
$notes = 'Ask Kuber AI for everyday budgeting tips in English, Hindi or Bengali. Review each message before sending. Your personal ledger remains available offline.'
.\scripts\Publish-KuberRelease.ps1 -Prepare -Candidate -Notes $notes
.\scripts\Publish-KuberRelease.ps1 -Verify
```

The script checks public release history. It accepts the first release only when GitHub returns a successful list with no stable releases and `-FirstRelease` was supplied. A failed lookup or a missing manifest on an established channel blocks preparation. For subsequent releases, the version name and numeric code must both increase. Never replace a published APK or reuse its tag.

After approval for the relevant Git operations and a clean tree, use the following command to prepare the release.

```powershell
.\scripts\Publish-KuberRelease.ps1 -Prepare -Notes $notes
.\scripts\Publish-KuberRelease.ps1 -Verify
```

Preparation runs proxy type checks and tests, Flutter analysis and tests, then builds a universal release APK. The equivalent build command from `mobile` uses only public values.

```powershell
flutter build apk --release --no-pub --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com --dart-define=UPDATE_CHECK_URL=https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json
```

The standard hackathon build uses the existing defaults for optional Family features. If distributing a Family-configured variant, preserve its separately reviewed public build settings and verify its links before using this workflow. Do not pass private credentials in Flutter defines or assets. Render is configured to deploy from main automatically. Before integrating, obtain deployment approval and follow the quota setup in proxy/README.md. Preserve the same Upstash database. Verify anonymous installation activation after consent, renewal after restart, local history clearing and shared quota enforcement before distribution. Keep all credentials out of the APK.

## Inspect the artifacts

The script checks the application ID, exact version, single signing certificate and signature before writing the five-field manifest. It computes the lowercase SHA-256 of the final signed APK and writes UTF-8 JSON without a BOM. Only `kuber-signed.apk` and `latest.json` belong in the release. Local metadata, notes files, private signing files and diagnostics stay off GitHub.

```powershell
. .\scripts\KuberReleaseTools.ps1
$v = Get-KuberVersion (Get-Content mobile/pubspec.yaml -Raw)
$tag = "v$($v.Name)"
$folder = "build\releases\$tag"
$apk = "$folder\kuber-signed.apk"
$tools = "$env:LOCALAPPDATA\Android\Sdk\build-tools\36.1.0"
& "$tools\apksigner.bat" verify --verbose --print-certs $apk
& "$tools\aapt.exe" dump badging $apk | Select-String '^package:'
(Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash.ToLowerInvariant()
Get-Content "$folder\latest.json" -Raw
```

Use your installed build-tools version if different. The signer certificate fingerprint stays constant. The APK checksum covers one exact signed file and goes in `sha256`. Installation digests are unrelated to signing. The other manifest fields are `versionName`, integer `versionCode`, `releaseNotes` and `apkUrl` pointing to `https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/download/vVERSION/kuber-signed.apk`. VERSION comes from the verified app version.

## Publishing and public verification

Obtain separate explicit approval to create the release tag and publish. Keep planning files on the feature branch. The script checks the remote main commit and compares its mobile and proxy trees to the clean build commit. That main commit must be locally available. If different, stop for an approved integration. If GitHub CLI is installed, authenticate privately through its normal login. Run the following only for an approved stable release.

```powershell
.\scripts\Publish-KuberRelease.ps1 -Publish
.\scripts\Publish-KuberRelease.ps1 -VerifyPublished
```

Review the target commit, tag, public notes, certificate and checksum. Enter the exact displayed confirmation only after approval. GitHub CLI creates the tag at that verified main commit and publishes the two explicit assets as the latest stable release. Never publish an incomplete draft. If verification fails after publication, inspect GitHub and run `-VerifyPublished` separately. Do not repeat publication blindly.

Without GitHub CLI, the script prints the verified target and stops. On the [releases page](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases), draft a release from that exact approved main commit using the displayed tag and title `Kuber VERSION`. Copy `notes.txt` into the description, attach only the matching APK and manifest, leave prerelease off and mark as latest. Publish only after approval and run `-VerifyPublished`.

Public verification uses unauthenticated HTTPS, requires a final HTTP 200 for both the moving and tagged manifest URLs and the APK, compares both manifests byte-for-byte, hashes the downloaded APK and verifies its signature, certificate, package and version. The channel is operational only after these checks pass.

## Future releases

Approve a higher version name and build number first, retain the existing identity, prepare an approved clean commit and supply reviewed user-facing notes. Never reuse `-FirstRelease` on an established channel. Each publish still requires explicit approval.

```powershell
$notes = Read-Host 'Public release notes'
.\scripts\Publish-KuberRelease.ps1 -Prepare -Notes $notes
.\scripts\Publish-KuberRelease.ps1 -Verify
# Only after publication approval
.\scripts\Publish-KuberRelease.ps1 -Publish
.\scripts\Publish-KuberRelease.ps1 -VerifyPublished
```

## Two-version device acceptance test

1. Use an isolated Android test device. Install signed A and create synthetic bills, budgets, expenses and preferences. Record totals and package version. Activate AI by accepting the privacy disclosure.
2. Use the same certificate and package to prepare B with a higher approved code. Compare both signatures. Publish B only with approval or use an isolated approved test channel configured in both builds.
3. Open A offline and with a missing manifest. Financial management must remain usable. Reconnect and relaunch A. Verify a nonblocking **View** notice and dismiss it without leaving a ledger editor. The notification appears inside Kuber at launch.
4. Use Settings → App Updates. Confirm the version and release notes. Choose Later first. On the next check choose Download. Test interrupted transfer, a corrupted synthetic APK on the isolated test channel and denied installation permission. No unverified file may reach the installer.
5. Allow installation from Kuber when Android asks. Confirm the Android installation explicitly. Android may stop the running process during installation. Never uninstall A or clear its data.
6. Open B and check the installed build, all recorded financial totals, preferences and AI renewal. Check that Settings reports the latest version after a successful manifest fetch. Record the device, versions, signer, checksum and result. Automated tests and public downloads alone do not prove data preservation on a device.
