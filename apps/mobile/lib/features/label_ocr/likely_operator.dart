import '../operator_identification/operator_evidence.dart';

/// Danny, 02/12/2026: when the reader is in doubt about the operator, the
/// question shows only the most likely one; the others stay one tap away
/// («Otro operador»), so the doubt is never hidden.
///
/// Order: the operator this label showed in the most frames (a mark seen
/// once, not enough to confirm it), then the operator of the container the
/// rider is filling, then the one used most in this load, then the first
/// registered.
({String id, String name})? mostLikelyOperator(
  List<({String id, String name})> operators, {
  Map<String, int> seenOnLabel = const {},
  String? selectedId,
  Map<String, int> uses = const {},
}) {
  if (operators.isEmpty) return null;
  String? brandOf(({String id, String name}) o) => OperatorEvidence.fromSelected(o.name)?.brand?.id;
  ({String id, String name})? bestSeen;
  var seen = 0;
  for (final o in operators) {
    final n = seenOnLabel[brandOf(o)] ?? 0;
    if (n > seen) {
      seen = n;
      bestSeen = o;
    }
  }
  if (bestSeen != null) return bestSeen;
  for (final o in operators) {
    if (o.id == selectedId) return o;
  }
  final byUse = [...operators]..sort((a, b) => (uses[b.id] ?? 0).compareTo(uses[a.id] ?? 0));
  return byUse.first;
}
