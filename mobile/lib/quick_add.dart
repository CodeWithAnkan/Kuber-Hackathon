import 'assistant/personal_language.dart';

import 'package:material_ui/material_ui.dart';

import 'carbon.dart';

enum QuickAction { camera, gallery, pdf, expense, bill, loans }

class QuickAddRoute extends ModalBottomSheetRoute<QuickAction>
    with GlassBarrier<QuickAction> {
  QuickAddRoute(
    BuildContext context, {
    required void Function(bool expense) manual,
  }) : super(
         isScrollControlled: true,
         useSafeArea: true,
         showDragHandle: false,
         backgroundColor: Colors.transparent,
         elevation: 0,
         constraints: const BoxConstraints(maxWidth: 560),
         modalBarrierColor: const Color(0x86000000),
         barrierLabel: MaterialLocalizations.of(context).scrimLabel,
         sheetAnimationStyle: AnimationStyle(
           duration: motionDuration(context, 300),
           reverseDuration: motionDuration(context, 225),
         ),
         builder: (ctx) => _QuickAdd((action) {
           if (ModalRoute.isCurrentOf(ctx) != true) return;
           if (action == QuickAction.expense || action == QuickAction.bill) {
             manual(action == QuickAction.expense);
           } else {
             Navigator.pop(ctx, action);
           }
         }),
       );
}

class _QuickAdd extends StatelessWidget {
  const _QuickAdd(this.choose);
  final ValueChanged<QuickAction> choose;

  Widget tile(
    BuildContext context,
    QuickAction action,
    IconData icon,
    String label,
    String hint, {
    bool wide = false,
    bool vertical = false,
  }) {
    final primary = action == QuickAction.camera;
    final ink = primary ? coal : ice;
    final badge = Container(
      width: primary
          ? 42
          : vertical
          ? 36
          : 30,
      height: primary
          ? 42
          : vertical
          ? 36
          : 30,
      decoration: BoxDecoration(
        color: primary ? coal : Colors.white.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: ice, size: primary ? 23 : 20),
    );
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.label(label),
          style: TextStyle(
            color: ink,
            fontSize: primary
                ? 16
                : vertical
                ? 15
                : 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          context.label(hint),
          style: TextStyle(
            color: primary ? const Color(0xff595d64) : silver,
            fontSize: primary ? 13 : 11.5,
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => choose(action),
        borderRadius: BorderRadius.circular(15),
        child: Container(
          alignment: Alignment.centerLeft,
          padding: EdgeInsets.all(
            primary
                ? 15
                : vertical
                ? 14
                : 11,
          ),
          decoration: BoxDecoration(
            color: primary ? ice : const Color(0xff242528),
            border: Border.all(color: primary ? ice : const Color(0x0fffffff)),
            borderRadius: BorderRadius.circular(15),
            boxShadow: primary ? const [...cardShadows, ...glow] : cardShadows,
          ),
          child: vertical
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [badge, const SizedBox(height: 12), copy],
                )
              : Row(
                  children: [
                    badge,
                    SizedBox(width: wide ? 12 : 8),
                    Expanded(child: copy),
                    if (wide)
                      Icon(
                        primary
                            ? Icons.arrow_forward_rounded
                            : Icons.chevron_right_rounded,
                        color: primary ? Colors.black54 : silver,
                        size: 21,
                      ),
                  ],
                ),
        ),
      ).withPress(),
    );
  }

  Widget pair(Widget left, Widget right) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: left),
        const SizedBox(width: 10),
        Expanded(child: right),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      border: Border(top: BorderSide(color: edge)),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xff1c1d21), Color(0xff0e0f11)],
      ),
    ),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 11, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.label('Quick Add'),
                        style: heading.copyWith(fontSize: 20),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        context.label('Scan a receipt or log an entry'),
                        style: caption,
                      ),
                    ],
                  ),
                ),
                IconButton.filled(
                  tooltip: context.label('Close'),
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: .07),
                    foregroundColor: silver,
                  ),
                  icon: const Icon(Icons.close_rounded, size: 21),
                ).withPress(),
              ],
            ),
            const SizedBox(height: 16),
            tile(
              context,
              QuickAction.camera,
              Icons.camera_alt_outlined,
              'Scan with Camera',
              'Auto-detect merchant & amount',
              wide: true,
            ),
            const SizedBox(height: 9),
            pair(
              tile(
                context,
                QuickAction.gallery,
                Icons.image_outlined,
                'Receipt Photo',
                'From gallery',
              ),
              tile(
                context,
                QuickAction.pdf,
                Icons.picture_as_pdf_outlined,
                'Local PDF',
                'Import invoice',
              ),
            ),
            const SizedBox(height: 23),
            Text(
              context.label('MANUAL ENTRY'),
              style: TextStyle(
                color: silver,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 10),
            pair(
              tile(
                context,
                QuickAction.expense,
                Icons.payments_outlined,
                'Add Expense',
                'Log a quick spend',
                vertical: true,
              ),
              tile(
                context,
                QuickAction.bill,
                Icons.edit_note_rounded,
                'Enter Bill',
                'Due date & amount',
                vertical: true,
              ),
            ),
            const SizedBox(height: 11),
            tile(
              context,
              QuickAction.loans,
              Icons.handshake_outlined,
              'Record a Loan',
              'Track lent or borrowed money',
              wide: true,
            ),
          ],
        ),
      ),
    ),
  );
}
