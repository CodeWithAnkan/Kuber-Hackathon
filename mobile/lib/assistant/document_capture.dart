import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../ledger.dart';
import '../receipt_import.dart';
import 'assistant_models.dart';
import 'assistant_strings.dart';
import 'assistant_transport.dart';

typedef DocumentImage = ({Uint8List bytes, String mime, String operation});
// Decode one frame locally and re-encode the pixels to omit file metadata
// (including camera coordinates). Preview exactly what the gateway will see.
Future<Uint8List> documentPixels(Uint8List input) async {
  const limit = 5 * 1024 * 1024;
  if (input.length > limit) throw const AssistantFailure(FailureCode.tooLarge);
  if (input.length < 32 ||
      !((input[0] == 255 && input[1] == 216 && input[2] == 255) ||
          (input[0] == 137 &&
              input[1] == 80 &&
              input[2] == 78 &&
              input[3] == 71)))
    throw const FormatException();
  final buffer = await ui.ImmutableBuffer.fromUint8List(input);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width * descriptor.height > 40000000)
        throw const AssistantFailure(FailureCode.tooLarge);
      final longest = descriptor.width > descriptor.height
          ? descriptor.width
          : descriptor.height;
      for (final maxSide in [2200, 1350]) {
        final scale = longest > maxSide ? maxSide / longest : 1.0;
        final codec = await descriptor.instantiateCodec(
          targetWidth: (descriptor.width * scale).round().clamp(1, maxSide),
          targetHeight: (descriptor.height * scale).round().clamp(1, maxSide),
        );
        try {
          if (codec.frameCount != 1) throw const FormatException();
          final frame = await codec.getNextFrame();
          try {
            final png = await frame.image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            if (png != null && png.lengthInBytes <= limit)
              return Uint8List.sublistView(png);
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
      throw const AssistantFailure(FailureCode.tooLarge);
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

Future<DocumentImage?> pickDocument(ReceiptSource source) async {
  File? cameraFile;
  try {
    final path = source == ReceiptSource.camera
        ? (await ImagePicker().pickImage(
            source: ImageSource.camera,
            maxWidth: 2400,
            maxHeight: 2400,
            imageQuality: 90,
          ))?.path
        : await documents.invokeMethod<String>('pick', source.name);
    if (path == null) return null;
    if (source == ReceiptSource.camera) cameraFile = File(path);
    final image = source == ReceiptSource.pdf
        ? await documents.invokeMethod<String>('render', {
            'path': path,
            'page': 0,
          })
        : path;
    if (image == null) throw const FormatException();
    final file = File(image);
    if (await file.length() > 5 * 1024 * 1024)
      throw const AssistantFailure(FailureCode.tooLarge);
    final bytes = await file.readAsBytes();
    return (
      bytes: await documentPixels(bytes),
      mime: 'image/png',
      operation: 'document:${sha256.convert(bytes)}',
    );
  } finally {
    await clearImportCache();
    if (cameraFile != null) {
      try {
        final cache = await getTemporaryDirectory();
        if (cameraFile.path.startsWith(cache.path + Platform.pathSeparator))
          await cameraFile.delete();
      } on FileSystemException {
        /* Temporary picker file was already removed. */
      }
    }
  }
}

Future<bool> documentImported(Ledger ledger, String operation) async {
  final row = await ledger
      .customSelect(
        'SELECT 1 FROM bills WHERE operation_id=? UNION ALL SELECT 1 FROM expenses WHERE operation_id=? LIMIT 1',
        variables: [
          Variable.withString(operation),
          Variable.withString(operation),
        ],
      )
      .getSingleOrNull();
  return row != null ||
      await ledger.imported(operation.substring('document:'.length));
}

final class DocumentJob {
  DocumentJob(this.id, this.operation, this.until) {
    if (!RegExp(r'^[a-f0-9-]{36}$').hasMatch(id) ||
        !RegExp(r'^document:[a-f0-9]{64}$').hasMatch(operation))
      throw const FormatException();
  }
  final String id, operation;
  final DateTime until;

  Future<DocumentDraft> poll(
    AssistantTransport transport,
    bool Function() active, {
    DateTime Function() now = DateTime.now,
    Future<void> Function(Duration) wait = Future<void>.delayed,
  }) async {
    void check() {
      if (!active()) throw const AssistantFailure(FailureCode.cancelled);
      if (!now().isBefore(until))
        throw const AssistantFailure(FailureCode.timeout);
    }

    for (var attempt = 0; attempt < 24; attempt++) {
      check();
      final reply = await transport.readDocument(id);
      check();
      switch (reply['status']) {
        case 'completed':
        case 'partially_completed':
          final result = await transport.readDocument(id, results: true);
          check();
          return DocumentDraft(result);
        case 'running':
        case 'pending':
          await wait(const Duration(seconds: 5));
        default:
          throw const AssistantFailure(FailureCode.upstreamBadResponse);
      }
    }
    throw const AssistantFailure(FailureCode.timeout);
  }
}

final class DocumentDraft {
  DocumentDraft(Map<String, dynamic> response) {
    partial = response['partial'] as bool;
    final rows = response['draft'] as List;
    if (rows.length != 7) throw const FormatException();
    for (final row in rows) {
      final field = row['field'] as String;
      if (!labels.containsKey(field) || values.containsKey(field))
        throw const FormatException();
      final text = row['value'] as String?;
      if (text != null && text.length > 240) throw const FormatException();
      values[field] = text;
      final confidence = row['confidence'] as num?;
      if (confidence != null && (confidence < 0 || confidence > 1))
        throw const FormatException();
      confidenceByField[field] = confidence;
      page[field] = row['page'] as int?;
    }
    final lines = response['items'] as List;
    if (lines.length > 15) throw const FormatException();
    for (final line in lines) {
      items.add((
        line['description'] as String? ?? '',
        line['amount'] as String? ?? '',
      ));
    }
  }
  static const labels = {
    'merchant': 'merchant',
    'documentDate': 'date',
    'dueDate': 'due',
    'description': 'item',
    'kind': 'receipt',
    'currency': 'value',
    'total': 'total',
  };
  late final bool partial;
  final values = <String, String?>{};
  final confidenceByField = <String, num?>{};
  final page = <String, int?>{};
  final items = <(String, String)>[];
  bool uncertain(String field) {
    if (values[field] == null ||
        partial ||
        (confidenceByField[field] ?? 0) < 0.85)
      return true;
    if (field == 'total') return amount.isEmpty;
    if (field == 'documentDate' || field == 'dueDate') {
      final invoice = date('documentDate'), due = date('dueDate');
      return date(field) == null ||
          (invoice != null && due != null && due.isBefore(invoice));
    }
    return false;
  }

  bool get blocked {
    final currency = values['currency']?.trim().toUpperCase();
    return (currency != null &&
            !{'INR', '₹', 'RS', 'RS.', 'RUPEES'}.contains(currency)) ||
        RegExp(
          r'refund|transfer|credit|reversal|chargeback',
          caseSensitive: false,
        ).hasMatch([values['kind'], values['description']].join(' ')) ||
        RegExp(r'[-−(]').hasMatch(values['total'] ?? '');
  }

  DateTime? date(String field) {
    final raw = values[field];
    if (raw == null || !RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(raw)) return null;
    final parsed = DateTime.tryParse(raw);
    return parsed != null &&
            parsed.year >= 1900 &&
            parsed.year <= 2100 &&
            day(parsed) == raw
        ? parsed
        : null;
  }

  String get amount {
    final raw = asciiDigits(values['total'] ?? '')
        .trim()
        .replaceFirst(RegExp(r'^(?:₹|INR|Rs\.?)\s*', caseSensitive: false), '');
    if (!RegExp(
      r'^(?:\d+|\d{1,3}(?:,\d{3})+|\d{1,2}(?:,\d{2})+,\d{3})(?:\.\d{1,2})?$',
    ).hasMatch(raw))
      return '';
    final decimal = raw.replaceAll(',', '');
    return parsePaise(decimal) == null ? '' : decimal;
  }
}
