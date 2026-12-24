import 'package:material_ui/material_ui.dart';

import 'carbon.dart';

const familyHint = TextStyle(fontSize: 12, color: silver);
const familySmall = TextStyle(fontSize: 11, color: silver);
const familyTitle = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w600,
  color: ice,
);
const familyBackground = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xff0b0c0e), Color(0xff121315)],
  ),
);

class FamilyCard extends StatelessWidget {
  const FamilyCard({
    super.key,
    required this.child,
    this.hero = false,
    this.padding = 16,
    this.radius = 16,
    this.onTap,
  });
  final Widget child;
  final bool hero;
  final double padding, radius;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        gradient: hero
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xff222326), Color(0xff161719)],
              )
            : null,
        color: hero ? null : const Color(0xff191a1c),
        border: Border.all(
          color: hero ? const Color(0x24ffffff) : const Color(0x17ffffff),
        ),
        boxShadow: cardShadows,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: corners,
          child: Padding(padding: EdgeInsets.all(padding + 1), child: child),
        ).withPress(),
      ),
    );
  }
}

class FamilyPill extends StatelessWidget {
  const FamilyPill(
    this.text, {
    super.key,
    this.icon,
    this.onTap,
    this.small = false,
  });
  final String text;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool small;
  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(40),
      child: AnimatedContainer(
        duration: motionDuration(context, 180),
        padding: EdgeInsets.symmetric(
          horizontal: small ? 6 : 9,
          vertical: small ? 2 : 4,
        ),
        decoration: BoxDecoration(
          color: const Color(0x11ffffff),
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: silver),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: small ? 10 : 11,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xffc4c7cf),
                ),
              ),
            ),
          ],
        ),
      ),
    ).withPress(),
  );
}

class FamilyButton extends StatelessWidget {
  const FamilyButton(
    this.text,
    this.icon,
    this.onPressed, {
    super.key,
    this.secondary = false,
    this.danger = false,
  });
  final String text;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool secondary, danger;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      boxShadow: secondary || onPressed == null ? null : glow,
    ),
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: secondary ? const Color(0x10ffffff) : ice,
        foregroundColor: danger
            ? const Color(0xffffb4ab)
            : secondary
            ? ice
            : coal,
        minimumSize: const Size(0, 52),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: secondary ? const BorderSide(color: edge) : BorderSide.none,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null)
            Icon(icon, size: 20)
          else
            const CircleAvatar(
              radius: 10,
              backgroundColor: coal,
              child: Text(
                'G',
                style: TextStyle(
                  color: ice,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: secondary ? FontWeight.w500 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ).withPress(),
  );
}

class FamilyShareOption extends StatelessWidget {
  const FamilyShareOption({
    super.key,
    required this.name,
    required this.value,
    required this.onChanged,
    required this.bulk,
  });
  final String name;
  final bool value, bulk;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: AnimatedSize(
      duration: motionDuration(context, 200),
      alignment: Alignment.topCenter,
      curve: Curves.easeOutCubic,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0x25000000),
          border: Border.all(color: value ? Colors.white38 : edge),
          borderRadius: BorderRadius.circular(12),
        ),
        child: InkWell(
          onTap: onChanged == null ? null : () => onChanged!(!value),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 18,
                  height: 22,
                  child: Checkbox(
                    value: value,
                    onChanged: onChanged == null
                        ? null
                        : (v) => onChanged!(v ?? false),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'Share with family',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (value) FamilyPill(name),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        value
                            ? 'Counts in both Personal and $name spending.'
                            : 'Off by default · Saved to Personal only',
                        style: familyHint,
                      ),
                      if (bulk && value)
                        const Text(
                          'Applies to the whole batch.',
                          style: TextStyle(fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ).withPress(),
      ),
    ),
  );
}
