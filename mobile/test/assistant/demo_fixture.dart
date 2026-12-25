import 'dart:math';

// Test isolates generate a format-valid value without loading gateway settings.
final syntheticDemoCode = 'KUBER-${100000 + Random.secure().nextInt(900000)}';
