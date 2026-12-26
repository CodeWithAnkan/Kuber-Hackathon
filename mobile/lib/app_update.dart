import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Configuration for update checks.
/// If [updateCheckUrl] is null, update checks are disabled.
class UpdateConfig {
  static const repository = 'https://github.com/CodeWithAnkan/Kuber-Hackathon';
  static const channel = '$repository/releases/latest/download/latest.json';
  final String? updateCheckUrl;

  const UpdateConfig({this.updateCheckUrl});

  factory UpdateConfig.fromEnvironment() {
    return UpdateConfig(
      updateCheckUrl: const String.fromEnvironment('UPDATE_CHECK_URL'),
    );
  }
}

/// Represents the latest release information from latest.json.
class AppRelease {
  final String versionName;
  final int versionCode;
  final String apkUrl;
  final String sha256;
  final String releaseNotes;

  AppRelease({
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    required this.sha256,
    required this.releaseNotes,
  });

  factory AppRelease.fromJson(Map<String, dynamic> json) {
    return AppRelease(
      versionName: json['versionName'] as String,
      versionCode: json['versionCode'] as int,
      apkUrl: json['apkUrl'] as String,
      sha256: json['sha256'] as String,
      releaseNotes: json['releaseNotes'] as String,
    );
  }

  /// Returns true if this release is newer than the current installed version.
  bool isNewerThan(int currentVersionCode) {
    return versionCode > currentVersionCode;
  }
}

/// Why an update check could not complete. Failures are never reported as
/// "up to date" — only a successful fetch and comparison can confirm that.
enum UpdateFailure {
  /// No update URL is configured.
  notConfigured,

  /// The device appears to have no network connectivity.
  offline,

  /// The request exceeded the configured timeout.
  timeout,

  /// The update host was unreachable, rate-limited or returned a server error.
  unavailable,

  /// The channel has no public latest.json yet.
  missingManifest,

  /// The manifest was fetched but could not be parsed or validated.
  invalidManifest,
}

extension UpdateFailureMessage on UpdateFailure {
  /// User-facing explanation. Never exposes endpoints or build configuration.
  String get userMessage => switch (this) {
    UpdateFailure.notConfigured => 'Update service is not configured.',
    UpdateFailure.offline => 'No internet connection. Please try again.',
    UpdateFailure.timeout => 'Update check timed out. Please try again.',
    UpdateFailure.unavailable => 'Update service temporarily unavailable.',
    UpdateFailure.missingManifest =>
      'No update information is available yet. Try again later.',
    UpdateFailure.invalidManifest => 'Unable to verify update information.',
  };
}

/// Explicit outcome of an update check.
///
/// [status] is [UpdateCheckStatus.upToDate] or
/// [UpdateCheckStatus.updateAvailable] only when the manifest was fetched and
/// verified successfully. [status] is [UpdateCheckStatus.failed] with
/// [failure] set for every other outcome, including "no internet".
enum UpdateCheckStatus { upToDate, updateAvailable, failed }

class UpdateCheckResult {
  const UpdateCheckResult(this.status, {this.release, this.failure});

  final UpdateCheckStatus status;

  /// Set only when [status] is [UpdateCheckStatus.updateAvailable].
  final AppRelease? release;

  /// Set only when [status] is [UpdateCheckStatus.failed].
  final UpdateFailure? failure;
}

/// State of an ongoing APK download.
class DownloadProgress {
  final int downloadedBytes;
  final int totalBytes;
  final bool isComplete;
  final String? error;

  DownloadProgress({
    required this.downloadedBytes,
    required this.totalBytes,
    this.isComplete = false,
    this.error,
  });

  double get progress {
    if (totalBytes <= 0) return 0.0;
    return downloadedBytes / totalBytes;
  }
}

/// Why an APK download could not complete.
enum ApkDownloadFailure {
  /// The transfer was interrupted or the server refused the request.
  interrupted,

  /// The downloaded bytes did not match the expected SHA-256 and were deleted.
  hashMismatch,

  /// The device does not have enough free storage.
  storage,

  /// Any other download failure.
  unavailable,
}

class ApkDownloadResult {
  const ApkDownloadResult.success(this.path) : failure = null;
  const ApkDownloadResult.failure(this.failure) : path = null;

  /// Local path of the verified APK, set only on success.
  final String? path;

  /// Set only when the download did not produce a verified APK.
  final ApkDownloadFailure? failure;
}

/// Handles in-app update checking and APK installation.
class AppUpdateChecker {
  final UpdateConfig config;
  final http.Client? httpClient;

  /// Timeout for the manifest request.
  final Duration checkTimeout;

  /// Stall timeout between chunks of the APK download.
  static const downloadChunkTimeout = Duration(seconds: 60);

  /// Directory the APK is written to. Exposed for tests; production uses the
  /// app cache directory.
  final Directory? downloadDirectory;

  Future<UpdateCheckResult>? _inFlightCheck;

  AppUpdateChecker({
    this.config = const UpdateConfig(),
    http.Client? client,
    this.checkTimeout = const Duration(seconds: 10),
    this.downloadDirectory,
  }) : httpClient = client ?? http.Client();

  /// Checks for updates by fetching latest.json.
  ///
  /// Every call performs a fresh request with cache-busting headers; a failed
  /// check is reported as [UpdateCheckStatus.failed], never as up-to-date.
  /// Concurrent calls share the in-flight request.
  Future<UpdateCheckResult> checkForUpdate() {
    return _inFlightCheck ??= _performCheck().whenComplete(() {
      _inFlightCheck = null;
    });
  }

  static final _digest = RegExp(r'^[a-fA-F0-9]{64}$');

  static bool _https(Uri? uri) =>
      uri != null &&
      uri.scheme == 'https' &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty &&
      !uri.hasFragment;

  bool _allowedApk(String value, {String? version}) {
    final uri = Uri.tryParse(value);
    if (!_https(uri)) return false;
    final source = config.updateCheckUrl;
    if (source == null || source.isEmpty) return true;
    final origin = Uri.tryParse(source);
    if (!_https(origin) || origin!.origin != uri!.origin) return false;
    if (origin.host != 'github.com') return true;
    if (source != UpdateConfig.channel) return false;
    final match = RegExp(
      r'^/CodeWithAnkan/Kuber-Hackathon/releases/download/v([0-9]+\.[0-9]+\.[0-9]+)/kuber-signed\.apk$',
    ).firstMatch(uri.path);
    return match != null &&
        !uri.hasQuery &&
        (version == null || match[1] == version);
  }

  Future<UpdateCheckResult> _performCheck() async {
    final url = config.updateCheckUrl;
    if (url == null || url.isEmpty) {
      return const UpdateCheckResult(
        UpdateCheckStatus.failed,
        failure: UpdateFailure.notConfigured,
      );
    }
    if (!_https(Uri.tryParse(url))) {
      return const UpdateCheckResult(
        UpdateCheckStatus.failed,
        failure: UpdateFailure.invalidManifest,
      );
    }
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersionCode = int.tryParse(packageInfo.buildNumber) ?? 0;

      final http.Response response;
      try {
        response = await httpClient!
            .get(Uri.parse(url), headers: const {'Cache-Control': 'no-cache'})
            .timeout(checkTimeout);
      } on TimeoutException {
        return const UpdateCheckResult(
          UpdateCheckStatus.failed,
          failure: UpdateFailure.timeout,
        );
      } on SocketException {
        return const UpdateCheckResult(
          UpdateCheckStatus.failed,
          failure: UpdateFailure.offline,
        );
      } on http.ClientException catch (e) {
        return UpdateCheckResult(
          UpdateCheckStatus.failed,
          failure: _isConnectivityError(e)
              ? UpdateFailure.offline
              : UpdateFailure.unavailable,
        );
      }

      if (response.statusCode != 200) {
        debugPrint('Update check failed: HTTP ${response.statusCode}');
        return UpdateCheckResult(
          UpdateCheckStatus.failed,
          failure: switch (response.statusCode) {
            404 => UpdateFailure.missingManifest,
            429 || >= 500 => UpdateFailure.unavailable,
            _ => UpdateFailure.invalidManifest,
          },
        );
      }

      final AppRelease release;
      try {
        final json = jsonDecode(utf8.decode(response.bodyBytes));
        if (json is! Map) {
          throw const FormatException('manifest is not an object');
        }
        release = AppRelease.fromJson(Map<String, dynamic>.from(json));
      } catch (_) {
        return const UpdateCheckResult(
          UpdateCheckStatus.failed,
          failure: UpdateFailure.invalidManifest,
        );
      }
      if (release.versionName.trim().isEmpty ||
          release.versionCode <= 0 ||
          !_allowedApk(release.apkUrl, version: release.versionName) ||
          !_digest.hasMatch(release.sha256)) {
        return const UpdateCheckResult(
          UpdateCheckStatus.failed,
          failure: UpdateFailure.invalidManifest,
        );
      }

      if (release.isNewerThan(currentVersionCode)) {
        debugPrint(
          'Update available: ${release.versionName} (build ${release.versionCode})',
        );
        return UpdateCheckResult(
          UpdateCheckStatus.updateAvailable,
          release: release,
        );
      }
      debugPrint('App is up to date');
      return const UpdateCheckResult(UpdateCheckStatus.upToDate);
    } catch (_) {
      // PackageInfo and other unexpected failures must not look like success.
      return const UpdateCheckResult(
        UpdateCheckStatus.failed,
        failure: UpdateFailure.unavailable,
      );
    }
  }

  static bool _isConnectivityError(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('socketexception') ||
        message.contains('failed host lookup') ||
        message.contains('network is unreachable');
  }

  /// Downloads the APK to the app cache directory and verifies its SHA-256.
  /// A failed or interrupted download never leaves a partial APK behind.
  Future<ApkDownloadResult> downloadApk(
    String url,
    String expectedSha256, {
    void Function(DownloadProgress)? onProgress,
  }) async {
    if (!_allowedApk(url) || !_digest.hasMatch(expectedSha256)) {
      return const ApkDownloadResult.failure(ApkDownloadFailure.unavailable);
    }
    File? apkFile;
    IOSink? sink;
    try {
      final dir = downloadDirectory ?? await getTemporaryDirectory();
      apkFile = File('${dir.path}/update.apk');
      if (await apkFile.exists()) {
        await apkFile.delete();
      }

      final streamedResponse = await httpClient!
          .send(http.Request('GET', Uri.parse(url)))
          .timeout(const Duration(seconds: 30));

      if (streamedResponse.statusCode != 200) {
        await streamedResponse.stream.drain<void>();
        return await _failDownload(
          ApkDownloadFailure.unavailable,
          apkFile,
          onProgress,
        );
      }

      final contentLength = streamedResponse.contentLength ?? -1;
      sink = apkFile.openWrite();
      var downloadedBytes = 0;

      final stream = streamedResponse.stream.timeout(downloadChunkTimeout).map((
        bytes,
      ) {
        downloadedBytes += bytes.length;
        onProgress?.call(
          DownloadProgress(
            downloadedBytes: downloadedBytes,
            totalBytes: contentLength,
          ),
        );
        return bytes;
      });

      await sink.addStream(stream);
      await sink.close();

      // Verify SHA-256 before the APK is offered for installation.
      final actualSha256 = (await sha256.bind(apkFile.openRead()).single)
          .toString();
      if (actualSha256.toLowerCase() != expectedSha256.toLowerCase()) {
        debugPrint(
          'SHA-256 mismatch: expected $expectedSha256, got $actualSha256',
        );
        return await _failDownload(
          ApkDownloadFailure.hashMismatch,
          apkFile,
          onProgress,
        );
      }

      onProgress?.call(
        DownloadProgress(
          downloadedBytes: downloadedBytes,
          totalBytes: contentLength,
          isComplete: true,
        ),
      );
      return ApkDownloadResult.success(apkFile.path);
    } catch (e) {
      debugPrint('Download failed: $e');
      try {
        await sink?.close();
      } catch (_) {}
      return _failDownload(classifyDownloadError(e), apkFile, onProgress);
    }
  }

  Future<ApkDownloadResult> _failDownload(
    ApkDownloadFailure failure,
    File? apkFile,
    void Function(DownloadProgress)? onProgress,
  ) async {
    try {
      if (apkFile != null && await apkFile.exists()) {
        await apkFile.delete();
      }
    } catch (_) {}
    onProgress?.call(
      DownloadProgress(downloadedBytes: 0, totalBytes: 0, error: failure.name),
    );
    return ApkDownloadResult.failure(failure);
  }

  /// Maps a download error to a user-facing failure kind. Exposed for tests.
  @visibleForTesting
  static ApkDownloadFailure classifyDownloadError(Object error) {
    if (error is TimeoutException ||
        error is SocketException ||
        error is http.ClientException ||
        error is HttpException) {
      return ApkDownloadFailure.interrupted;
    }
    if (error is FileSystemException) {
      return error.osError?.errorCode == 28
          ? ApkDownloadFailure.storage
          : ApkDownloadFailure.unavailable;
    }
    return ApkDownloadFailure.unavailable;
  }

  /// Cancels any ongoing download.
  void cancelDownload() {
    httpClient?.close();
  }

  /// Cleans up the downloaded APK file.
  Future<void> cleanup() async {
    try {
      final cacheDir = await getTemporaryDirectory();
      final apkFile = File('${cacheDir.path}/update.apk');
      if (await apkFile.exists()) {
        await apkFile.delete();
      }
    } catch (e) {
      debugPrint('Cleanup failed: $e');
    }
  }

  /// Disposes the HTTP client.
  void dispose() {
    httpClient?.close();
  }
}

/// Platform channel for installing the downloaded APK.
class ApkInstaller {
  static const MethodChannel _channel = MethodChannel('kuberai/apkInstaller');

  /// Installs the APK at the given path.
  /// Returns true if the installation was initiated successfully.
  static Future<bool> installApk(String apkPath) async {
    try {
      final result = await _channel.invokeMethod<bool>('installApk', {
        'apkPath': apkPath,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Failed to install APK: ${e.message}');
      return false;
    } catch (e) {
      debugPrint('Failed to install APK: $e');
      return false;
    }
  }

  /// Checks if the app has permission to install APKs.
  static Future<bool> hasInstallPermission() async {
    try {
      final result = await _channel.invokeMethod<bool>('hasInstallPermission');
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Failed to check install permission: ${e.message}');
      return false;
    } catch (e) {
      debugPrint('Failed to check install permission: $e');
      return false;
    }
  }

  /// Requests permission to install APKs.
  /// Returns true if permission was granted or already had permission.
  static Future<bool> requestInstallPermission() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'requestInstallPermission',
      );
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Failed to request install permission: ${e.message}');
      return false;
    } catch (e) {
      debugPrint('Failed to request install permission: $e');
      return false;
    }
  }
}
