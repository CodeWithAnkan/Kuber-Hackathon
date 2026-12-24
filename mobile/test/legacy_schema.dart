import 'package:kuberai_mobile/ledger.dart';

// Migration tests reconstruct earlier schemas from a new database.
Future<void> removeLoanAndNoteSchema(Ledger ledger) async {
  await ledger.customStatement('ALTER TABLE expenses DROP COLUMN vendor');
  await ledger.customStatement('DROP TABLE repayments');
  await ledger.customStatement('DROP TABLE loans');
  await ledger.customStatement('ALTER TABLE expenses DROP COLUMN note');
  await ledger.customStatement('ALTER TABLE bills DROP COLUMN note');
}
