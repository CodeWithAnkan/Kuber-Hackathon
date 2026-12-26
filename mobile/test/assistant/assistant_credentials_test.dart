import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/assistant/assistant_credentials.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final vault = AssistantCredentials(Uri.https('gateway.invalid'));
  final now = DateTime.utc(2026, 12, 25);
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test('legacy consent cannot activate anonymous sessions', () async {
    FlutterSecureStorage.setMockInitialValues({
      'kuber.ai.session': '{"origin":"https://gateway.invalid","consent":2,"code":"synthetic-old"}',
    });
    final saved = await vault.load(now);
    expect(saved.enabled, isFalse);
  });
  test('opt-in, restore, expire and disable', () async {
    expect((await vault.load(now)).enabled, false);
    await vault.save(null);
    expect((await vault.load(now)).enabled, true);
    final later = now.add(const Duration(minutes: 15));
    await vault.save(AssistantSession('synthetic', later));
    expect((await vault.load(now)).session?.accessToken, 'synthetic');
    expect((await vault.load(later)).session, isNull);
    expect((await vault.load(now)).session, isNull);
    await vault.clear();
    expect((await vault.load(now)).enabled, false);
  });
  test('another gateway cannot reuse consent or the token', () async {
    await vault.save(
      AssistantSession('synthetic', now.add(const Duration(minutes: 1))),
    );
    final other = AssistantCredentials(Uri.https('other.invalid'));
    expect((await other.load(now)).enabled, false);
    expect((await vault.load(now)).session, isNull);
  });
}
