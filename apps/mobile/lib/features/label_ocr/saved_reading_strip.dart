import 'package:flutter/material.dart';

import '../postal/address_pattern.dart';

/// «Leído» notice approved by Danny (24/11/2026): a strip under the reading
/// box, never over it, that stays until the next confirmed reading. It shows
/// operator, portal, floor and zone only; doubts are resolved before saving
/// with the one-tap correction, so there is no warning line.
class SavedReadingStrip extends StatelessWidget {
  const SavedReadingStrip({
    super.key,
    required this.operatorLabel,
    required this.street,
    required this.zoneName,
  });

  final String operatorLabel;
  final String street;
  final String zoneName;

  static const _surface = Color(0xFF191F2D);
  static const _lime = Color(0xFFC1F019);
  static const _ink = Color(0xFF102D33);

  /// «Portal 7 · Piso 1D · Zona A», leaving out what the label does not have.
  static String details(String street, String zoneName) {
    final p = addressPattern(street);
    return [
      if (p.portal.trim().isNotEmpty) 'Portal ${p.portal.trim()}',
      if (p.floor.trim().isNotEmpty) 'Piso ${p.floor.trim().toUpperCase()}',
      if (zoneName.trim().isNotEmpty) 'Zona ${zoneName.trim()}',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final line2 = details(street, zoneName);
    return IgnorePointer(
      child: Semantics(
        liveRegion: true,
        label: 'Leído, $operatorLabel. $line2',
        excludeSemantics: true,
        child: DecoratedBox(
          key: const ValueKey('saved-reading-strip'),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _lime, width: 2),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(color: _lime, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, color: _ink, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Leído · $operatorLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                    if (line2.isNotEmpty)
                      Text(line2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xFFCFD6E2), fontSize: 14)),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
