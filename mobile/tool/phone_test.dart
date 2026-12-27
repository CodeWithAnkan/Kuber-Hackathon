import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../lib/assistant/assistant_config.dart';
import '../lib/main.dart' as app;

Future<void> main() {
  final origin = Uri.parse('https://127.0.0.1:8443');
  if (AssistantConfig.resolve()?.origin != origin) {
    throw StateError('The phone test requires the loopback gateway.');
  }
  final trust = SecurityContext()
    ..setTrustedCertificatesBytes(
      base64Decode(const String.fromEnvironment('KUBER_PHONE_TEST_CERT')),
    );
  return http.runWithClient(
    app.main,
    () => IOClient(HttpClient(context: trust)..findProxy = (_) => 'DIRECT'),
  );
}
