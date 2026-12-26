import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'carbon.dart';
import 'assistant/assistant_strings.dart';
import 'assistant/personal_strings.dart';
import 'assistant/assistant_preferences.dart';

const _white = Color(0xffffffff);
const _light = Color(0xfff8fafc);
const _silver = Color(0xffc4c7ca);
const _gray = Color(0xff94a3b8);
const _muted = Color(0xff64748b);
const _dim = Color(0xff475569);
const _pale = Color(0xffe2e8f0);
const _ice = Color(0xffe5e7eb);
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

// Paint at the launcher's aspect ratio with the app's bundled fonts. Android
// retains the finished image and provides native tap targets and accessibility.
class WidgetArt {
  WidgetArt(this.now, this.data, Map target) : kind = target['kind'] as String {
    final baseWidth = kind == 'today' ? 176.0 : 360.0;
    final baseHeight = kind == 'entry' ? 84.0 : 176.0;
    final width = target['width'] as int, height = target['height'] as int;
    final available = width <= 0 || height <= 0
        ? Size(baseWidth, baseHeight)
        : Size(width.toDouble(), height.toDouble());
    // Consume extra vertical padding before shrinking type on short launchers.
    final minimumHeight = kind == 'entry' ? 54.0 : 156.0;
    final scale = math.min(
      available.width / baseWidth,
      available.height / minimumHeight,
    );
    w = available.width / scale;
    h = available.height / scale;
    // Bound bitmap memory even if the launcher stretches a widget across a tablet.
    ratio = math.min(
      (target['density'] as num).toDouble() * scale,
      math.min(1200 / w, 720 / h),
    );
  }

  final String kind;
  final DateTime now;
  final Map<String, Object> data;
  late final double w, h, ratio;
  late final Canvas canvas;
  String description = '';
  final lang = AssistantPreferences.current.value;
  bool get english => lang.index == 0;
  String copy(String source) => personalPhrases[source]![lang.index];
  String get month =>
      english ? _months[now.month - 1] : monthNames[lang.index][now.month - 1];

  String _amount(String value) {
    if (!english)
      return lang.amount(int.parse(value.replaceAll(RegExp(r'[^0-9]'), '')));
    return value.replaceAllMapped(
      RegExp(r'\d(?=(?:\d{3})+\.)'),
      (match) => '${match[0]},',
    );
  }

  Future<Uint8List> paint() async {
    final recorder = ui.PictureRecorder();
    canvas = Canvas(recorder)..scale(ratio);
    final bounds = Rect.fromLTWH(0, 0, w, h);
    final surface = RRect.fromRectAndRadius(
      bounds,
      Radius.circular(kind == 'entry' ? 24 : 28),
    );
    canvas.save();
    canvas.clipRRect(surface);
    canvas.save();
    canvas.scale(
      1.2 * w,
      (kind == 'analytics' || kind == 'loans' ? .9 : 1) * h,
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 1, 1.2),
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          1,
          const [Color(0xff232426), Color(0xff131416), coal],
          const [0, .45, 1],
        ),
    );
    canvas.restore();
    _edge(surface, .2, .12, .06);
    canvas.drawLine(
      const Offset(0, 1.5),
      Offset(w, 1.5),
      Paint()
        ..color = const Color(0x14ffffff)
        ..strokeWidth = 1,
    );
    switch (kind) {
      case 'today':
        _daily();
      case 'analytics':
        _analytics();
      case 'loans':
        _loans();
      case 'entry':
        _entry();
      default:
        throw ArgumentError.value(kind);
    }
    canvas.restore();
    final picture = recorder.endRecording();
    final image = await picture.toImage((w * ratio).ceil(), (h * ratio).ceil());
    picture.dispose();
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      return bytes!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  void _edge(RRect shape, double top, double left, double bottom) {
    final bounds = shape.outerRect;
    canvas.drawRRect(
      shape.deflate(.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..shader = ui.Gradient.linear(
          bounds.topLeft,
          bounds.bottomRight,
          [
            _white.withValues(alpha: top),
            _white.withValues(alpha: left),
            _white.withValues(alpha: bottom),
          ],
          const [0, .4, 1],
        ),
    );
  }

  double _text(
    String value,
    double x,
    double centerY,
    double size,
    Color color, {
    int weight = 500,
    double tracking = 0,
    double? maxWidth,
    bool right = false,
    bool truncate = false,
    IconData? icon,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontFamily: icon?.fontFamily ?? 'Geist',
          fontSize: size,
          color: color,
          fontVariations: icon == null
              ? [ui.FontVariation('wght', weight.toDouble())]
              : null,
          fontFeatures: icon == null
              ? const [ui.FontFeature.tabularFigures()]
              : null,
          letterSpacing: tracking * size,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: truncate ? '…' : null,
    )..layout(maxWidth: truncate ? maxWidth! : double.infinity);
    final fit = math.min(1.0, (maxWidth ?? w) / math.max(1, painter.width));
    final width = painter.width * fit;
    canvas.save();
    canvas.translate(right ? x - width : x, centerY - painter.height * fit / 2);
    canvas.scale(fit);
    painter.paint(canvas, Offset.zero);
    canvas.restore();
    painter.dispose();
    return width;
  }

  void _icon(
    IconData icon,
    double x,
    double y,
    double size,
    Color color, {
    double? circle,
    double fill = .1,
    double border = .15,
  }) {
    if (circle != null) {
      final center = Offset(x, y);
      canvas.drawCircle(
        center,
        circle / 2,
        Paint()..color = _white.withValues(alpha: fill),
      );
      canvas.drawCircle(
        center,
        circle / 2 - .5,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = _white.withValues(alpha: border),
      );
    }
    _text(
      String.fromCharCode(icon.codePoint),
      x - size / 2,
      y,
      size,
      color,
      icon: icon,
    );
  }

  void _header(
    IconData icon,
    String title, {
    String? badge,
    Color badgeColor = _silver,
  }) {
    final daily = kind == 'today';
    _icon(icon, 28, 28, 14, _white, circle: 24);
    final end =
        (daily ? 46.0 : 48.0) +
        _text(
          title,
          daily ? 46 : 48,
          28,
          daily ? 12 : 13,
          _white,
          weight: 600,
          tracking: -.01,
        );
    _icon(Icons.arrow_outward, w - 24, 28, daily ? 15 : 16, _gray);
    if (badge == null) return;
    final loan = kind == 'loans';
    final width = _text(
      badge,
      w - 46,
      28,
      loan ? 10 : 11,
      badgeColor,
      right: true,
      maxWidth: w - end - 64,
    );
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w - 46 - width / 2, 28),
        width: width + 16,
        height: loan ? 21 : 22,
      ),
      const Radius.circular(12),
    );
    canvas.drawRRect(
      pill,
      Paint()..color = _white.withValues(alpha: loan ? .06 : .07),
    );
    _edge(pill, .1, .1, .1);
  }

  void _dashed(RRect shape) {
    canvas.drawRRect(shape, Paint()..color = const Color(0x07ffffff));
    final path = Path()..addRRect(shape.deflate(.5));
    final dashed = Path();
    for (final metric in path.computeMetrics()) {
      for (var i = 0.0; i < metric.length; i += 6) {
        dashed.addPath(metric.extractPath(i, i + 3), Offset.zero);
      }
    }
    canvas.drawPath(
      dashed,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0x1fffffff),
    );
  }

  void _bar(double y, int? percent, {int rank = 0}) {
    final bounds = Rect.fromLTWH(16, y, w - 32, 6);
    final track = RRect.fromRectAndRadius(bounds, const Radius.circular(3));
    if (percent == null) {
      _dashed(track);
      return;
    }
    canvas.drawRRect(track, Paint()..color = const Color(0x10ffffff));
    if (percent <= 0) return;
    final length = bounds.width * percent.clamp(0, 100) / 100;
    final fill = RRect.fromRectAndRadius(
      Rect.fromLTWH(16, y, length, 6),
      const Radius.circular(3),
    );
    if (rank == 0) {
      canvas.drawRRect(
        fill,
        Paint()
          ..color = const Color(0x59ffffff)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    final colors = const [
      [_ice, _white],
      [_gray, _silver],
      [_dim, _gray],
    ][rank];
    canvas.drawRRect(
      fill,
      Paint()
        ..shader = ui.Gradient.linear(
          bounds.topLeft,
          Offset(16 + length, y),
          colors,
        ),
    );
  }

  void _dot(double x, double y, Color? color) {
    final center = Offset(x, y);
    if (color == _white) {
      canvas.drawCircle(
        center,
        3,
        Paint()
          ..color = const Color(0x99ffffff)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
    canvas.drawCircle(
      center,
      color == null ? 2.5 : 3,
      Paint()
        ..style = color == null ? PaintingStyle.stroke : PaintingStyle.fill
        ..color = color ?? const Color(0x4dffffff),
    );
  }

  void _daily() {
    _header(Icons.today_outlined, lang.tr('today'));
    final count = data['count'] as int;
    final empty = count == 0;
    final limit = data['limit'];
    final percent = data['percent'] as int?;
    final caption = !english
        ? "${copy('Daily limit')} · ${limit == null ? '—' : _amount(limit as String)}"
        : limit == null
        ? 'No daily limit'
        : 'of ${_amount(limit as String)} daily limit';
    final expenses = !english
        ? "${copy('Expenses')} · ${lang.digits('$count')}"
        : count == 1
        ? '1 expense'
        : '$count expenses';
    final share = lang.digits(
      percent == null ? (empty ? '0%' : '—') : '$percent%',
    );
    final amount = _amount(data['today'] as String);
    _text(
      amount,
      16,
      h / 2 - 17,
      28,
      empty ? _muted : _white,
      weight: 700,
      tracking: -.03,
      maxWidth: w - 32,
    );
    _text(
      caption,
      16,
      h / 2 + 11,
      11,
      empty ? _muted : _gray,
      maxWidth: w - 32,
    );
    _bar(h - 45, empty ? null : percent);
    _text(
      expenses,
      16,
      h - 23,
      10,
      empty ? _muted : _silver,
      maxWidth: (w - 32) * .6,
    );
    _text(
      share,
      w - 16,
      h - 23,
      10,
      empty ? _muted : _gray,
      right: true,
      maxWidth: (w - 32) * .38,
    );
    description =
        '${lang.tr('today')}, $amount, $caption, $expenses${percent == null ? "" : ", $share"}';
  }

  void _analytics() {
    final total = _amount(data['month'] as String);
    final compact = total.endsWith('.00')
        ? total.substring(0, total.length - 3)
        : total;
    _header(
      Icons.donut_large,
      copy('Top Spending'),
      badge: '$month · $compact',
    );
    final rows = data['categories'] as List;
    description = english
        ? 'Top spending, $month, $total'
        : '${copy('Top Spending')}, $month, $total';
    for (var i = 0; i < 3; i++) {
      final item = i < rows.length ? rows[i] as Map : null;
      final percent = item?['share'] as int?;
      final name = item == null
          ? (english ? 'No category yet' : '—')
          : english
          ? titleCase(item['name'] as String)
          : lang.categoryName(item['name'] as String);
      final amount = item == null ? '—' : _amount(item['amount'] as String);
      final share = lang.digits(percent == 0 ? '<1%' : '${percent ?? 0}%');
      final tone = const [_white, _pale, Color(0xffcbd5e1)][i];
      final first = 55.0 + (h - 156).clamp(0, 20) / 2;
      final y = first + i * (h - 35 - first) / 2;
      _dot(19, y, item == null ? null : const [_white, _silver, _muted][i]);
      _text(
        share,
        w - 16,
        y,
        12,
        item == null ? _dim : tone,
        weight: 600,
        right: true,
      );
      final width = _text(
        amount,
        w - 60,
        y,
        11,
        item == null ? _dim : _gray,
        right: true,
        maxWidth: (w - 86) * .5,
        weight: 400,
      );
      _text(
        name,
        28,
        y,
        12,
        item == null ? _muted : (i == 0 ? _light : tone),
        weight: item == null ? 400 : 500,
        maxWidth: w - width - 98,
        truncate: true,
      );
      _bar(y + 13, percent, rank: i);
      if (item != null) description += ', $name $amount $share';
    }
  }

  void _loans() {
    final empty = data['lentCount'] == 0 && data['borrowedCount'] == 0;
    _header(
      Icons.account_balance_wallet_outlined,
      english ? 'Ongoing Loans' : lang.tr('loan'),
      badge: english ? 'With interest' : copy('Interest'),
      badgeColor: empty ? _muted : _gray,
    );
    description = english
        ? 'Ongoing loans with interest'
        : lang.tr('loan') + ' · ' + copy('Interest');
    final width = (w - 42) / 2;
    for (final borrowed in [false, true]) {
      final key = borrowed ? 'borrowed' : 'lent';
      final count = data['${key}Count'] as int;
      final zero = count == 0;
      final x = borrowed ? width + 26 : 16.0;
      final box = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, 52, width, h - 68),
        const Radius.circular(18),
      );
      if (zero) {
        _dashed(box);
      } else {
        canvas.drawRRect(box, Paint()..color = const Color(0x0cffffff));
        _edge(box, .14, .09, .04);
      }
      final heading = !english
          ? copy(borrowed ? 'Money borrowed' : 'Money lent')
          : borrowed
          ? 'To Repay'
          : 'To Receive';
      final amount = _amount(data[key] as String);
      final active = !english
          ? "${copy('Active')} · ${lang.digits('$count')}"
          : count == 1
          ? '1 active loan'
          : '$count active loans';
      _text(
        heading,
        x + 12,
        74,
        11,
        zero ? _gray : _silver,
        maxWidth: width - 48,
      );
      _icon(
        borrowed ? Icons.north_east : Icons.south_west,
        x + width - 22,
        74,
        13,
        zero
            ? _muted
            : borrowed
            ? _silver
            : _white,
        circle: 20,
        fill: zero
            ? .05
            : borrowed
            ? .07
            : .1,
        border: zero || borrowed ? .1 : .15,
      );
      _text(
        amount,
        x + 12,
        h - 61,
        20,
        zero
            ? _muted
            : borrowed
            ? _pale
            : _white,
        weight: 700,
        tracking: -.02,
        maxWidth: width - 24,
      );
      _dot(
        x + 15,
        h - 37,
        zero
            ? null
            : borrowed
            ? _gray
            : _white,
      );
      _text(
        active,
        x + 24,
        h - 37,
        11,
        zero ? _muted : _gray,
        weight: 400,
        maxWidth: width - 36,
      );
      description += ', $heading $amount, $active';
    }
  }

  void _entry() {
    const ink = Color(0xff0b0c0e);
    final width = (w - 30) / 2;
    for (final bill in [false, true]) {
      final x = bill ? 20 + width : 10.0;
      final rect = Rect.fromLTWH(x, 10, width, h - 20);
      final button = RRect.fromRectAndRadius(rect, const Radius.circular(16));
      if (bill) {
        canvas.drawRRect(button, Paint()..color = const Color(0x0fffffff));
        _edge(button, .16, .10, .05);
        _icon(
          Icons.receipt_long_outlined,
          x + 30,
          h / 2,
          18,
          _white,
          circle: 32,
        );
      } else {
        canvas.drawRRect(
          button.shift(const Offset(0, 4)),
          Paint()
            ..color = const Color(0x2effffff)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
        canvas.drawRRect(
          button,
          Paint()
            ..shader = ui.Gradient.linear(rect.topLeft, rect.bottomLeft, const [
              _white,
              _ice,
            ]),
        );
        canvas.drawCircle(
          Offset(x + 30, h / 2),
          16,
          Paint()..color = const Color(0x1a000000),
        );
        _icon(Icons.add_circle_outline, x + 30, h / 2, 18, ink);
      }
      _text(
        english
            ? (bill ? 'Add Bill' : 'Add Expense')
            : lang.tr(bill ? 'addBill' : 'add'),
        x + 56,
        h / 2 - 7,
        13,
        bill ? _light : ink,
        weight: 600,
        tracking: -.01,
        maxWidth: width - 70,
      );
      _text(
        english
            ? (bill ? 'Invoice or manual' : 'Today · $month ${now.day}')
            : bill
            ? lang.tr('invoice')
            : lang.tr('today'),
        x + 56,
        h / 2 + 9,
        10,
        bill ? _gray : _dim,
        maxWidth: width - 70,
      );
    }
  }
}
