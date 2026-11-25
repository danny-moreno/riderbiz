import '../../data/local/capture_assignment_database.dart';
import '../label_ocr/real_label_probe_session.dart';
import 'capture_assignment_store.dart';

/// One automatic admission per confirmed reading. The scanner can immediately
/// read the next label while a repeated address requires an explicit decision.
class CaptureAssignmentController {
  static const operatorMismatchMessage =
      'El paquete leído no corresponde al operador seleccionado. Selecciona el operador correcto.';

  CaptureAssignmentController({
    required this.store,
    required this.loadId,
    required this.onChanged,
    this.onSaved,
    this.beforeSave,
    this.selectedOperator,
    this.onDiagnostic,
    this.count = 0,
    Set<(String, String)>? knownPieces,
  }) : _knownPieces = knownPieces ?? {};
  final CaptureAssignmentStore store;
  final String loadId;
  final String? Function()? selectedOperator;
  final void Function() onChanged;
  final Future<void> Function(String captureId)? beforeSave;
  final void Function(CaptureParcel, RealLabelProbeSnapshot)? onSaved;
  final void Function(String)? onDiagnostic;
  String? _lastBlock;
  final Set<(String, String)> _knownPieces;
  RealLabelProbeSnapshot? get pendingSnapshot => _pending;
  // Test 24/11/2026: two GLS labels shared another reference number, and the
  // second was silently taken as «ya leído». Only codes with a known format
  // mean «ya leído» on their own; an equal reference number asks the rider.
  bool isKnownPiece(RealLabelProbeSnapshot? s) => s != null && _eligible(s) &&
      s.pieceKey != null && !s.pieceKey!.startsWith('X:') && _knownPieces.any((k) =>
          k.$1 == s.operatorEvidence.brand!.id && amazonPieceKeysMatch(k.$2, s.pieceKey!));

  // Same package re-read = same key: no recipient name and no spacing or
  // punctuation (they change between frames of the same label).
  String _key(RealLabelProbeSnapshot s) =>
      '${s.operatorEvidence.brand?.id}${s.operatorEvidence.via == null ? '' : '(${s.operatorEvidence.via})'}|${(s.draft.addressKeyFor(includeRecipient: false) ?? '').toUpperCase().replaceAll(RegExp(r'[^A-Z0-9|ÁÉÍÓÚÑ]'), '')}|${s.pieceKey ?? ''}';

  static String carrierKey(String value) {
    final key = value.toLowerCase().replaceAll(RegExp(r'[\s._-]+'), '');
    return key == 'amazonlogistics' || key == 'amazonshipping' ? 'amazon' : key;
  }

  /// DHL works in Spain as two last-mile networks with their own tariffs
  /// (DHL Express and DHL eCommerce, formerly DHL Parcel) under one printed
  /// brand. The rider's configured network is accepted for that brand.
  static const _dhlNetworks = {'dhl', 'dhlparcel', 'dhlecommerce', 'dhlexpress'};

  /// True when a configured operator name is the detected carrier.
  static bool sameCarrier(String configured, String detected) {
    final a = carrierKey(configured), b = carrierKey(detected);
    if (a.isEmpty || b.isEmpty) return false;
    return a == b || (b == 'dhl' && _dhlNetworks.contains(a)) || (a == 'dhl' && _dhlNetworks.contains(b));
  }

  int count;
  bool busy = false;
  bool _disposed = false;
  bool _pendingAnother = false;
  String? error;
  CaptureAssignmentProblem? problem;
  CaptureParcel? lastSaved;
  RealLabelProbeSnapshot? lastSnapshot, _pending;
  String? _attemptId, _blockedKey, _savedKey;
  Future<void>? work;
  bool get needsRetry => _pending != null && !busy;

  /// The standalone diagnostic has no account. The workspace always supplies
  /// a live selection, even while a switch is pending or no carrier is set.
  String? operatorIssue(RealLabelProbeSnapshot snapshot) {
    final selection = selectedOperator;
    if (selection == null) return null;
    final name = selection()?.trim();
    if (name == null || name.isEmpty) return 'Selecciona un operador para leer.';
    final evidence = snapshot.operatorEvidence;
    final brand = evidence.brand;
    if (evidence.conflict) return 'Hay señales de varios operadores. Reencuadra la etiqueta.';
    // Amazon: the 2D code only identifies the label layout (its logo falls
    // outside the frame). Once Amazon is identified, the confirmed address
    // is enough to save; the four digits, when read, only tell apart
    // packages for the same destination (RB-OCR-039).
    if (!evidence.isKnown || brand == null) {
      if (carrierKey(name) == 'amazon') {
        return 'Incluye el código 2D superior izquierdo, sus cuatro cifras y la dirección en el recuadro.';
      }
      return 'Operador sin verificar. Mantén el destinatario en el recuadro y muestra también el nombre o el logo del transportista.';
    }
    if (!snapshot.operatorRepeated) return 'Comprobando el operador de la etiqueta…';
    // Operator IDs in the workspace identify accounts/tariffs. Compare the
    // configured name to the detected carrier, never to the recipient text.
    if (!sameCarrier(name, brand.id) && !sameCarrier(name, brand.name)) {
      return operatorMismatchMessage;
    }
    return null;
  }

  bool _eligible(RealLabelProbeSnapshot s) =>
      s.accepted &&
      s.operatorRepeated &&
      s.operatorEvidence.isKnown &&
      !s.operatorEvidence.conflict &&
      operatorIssue(s) == null;

  /// Why a snapshot is not saved. Metadata only: no address, name or digits.
  String? _blockReason(RealLabelProbeSnapshot s) {
    if (!s.accepted) return 'not_accepted';
    if (!s.operatorEvidence.isKnown) return 'operator_unknown';
    if (!s.operatorRepeated) return 'operator_not_repeated';
    if (operatorIssue(s) != null) return 'operator_issue';
    if (s.readingPiece) return 'reading_piece';
    if (s.amazonModel01Confirmed && s.pieceKey == null) return 'amazon_digits_missing';
    if (isKnownPiece(s)) return 'known_piece';
    if (_key(s) == _blockedKey) return 'same_key_blocked';
    return null;
  }

  void _diagnose(RealLabelProbeSnapshot? s) {
    if (onDiagnostic == null || s == null || !s.confirmed) return;
    final reason = _blockReason(s);
    if (reason == _lastBlock) return;
    _lastBlock = reason;
    if (reason != null) onDiagnostic!('REAL_OCR_BLOCKED reason=$reason');
  }

  Future<void> observe(RealLabelProbeSnapshot? s) {
    _diagnose(s);
    if (_disposed ||
        busy ||
        needsRetry ||
        s == null ||
        !_eligible(s) ||
        s.readingPiece ||
        (s.amazonModel01Confirmed && s.pieceKey == null) ||
        isKnownPiece(s) ||
        _key(s) == _blockedKey) {
      return Future.value();
    }
    return work = _commit(s, newCaptureId(), false);
  }

  bool canRegisterAnother(RealLabelProbeSnapshot? s) =>
      !_disposed &&
      !busy &&
      !needsRetry &&
      s != null &&
      _eligible(s) &&
      !s.readingPiece && !isKnownPiece(s) &&
      _key(s) == _blockedKey &&
      (problem == CaptureAssignmentProblem.duplicateAddress ||
          (s.pieceKey == null && !s.amazonModel01Confirmed && _savedKey == _blockedKey));

  Future<void> registerAnother(RealLabelProbeSnapshot? s) {
    if (!canRegisterAnother(s)) return Future.value();
    return work = _commit(s!, newCaptureId(), true);
  }

  Future<void> retry() {
    if (_disposed || busy || !needsRetry) return Future.value();
    final issue = operatorIssue(_pending!);
    if (issue != null) {
      error = issue;
      onChanged();
      return Future.value();
    }
    return work = _commit(_pending!, _attemptId!, _pendingAnother);
  }

  void readAgain() {
    if (_disposed || busy) return;
    _pending = null;
    _attemptId = null;
    _blockedKey = null;
    error = null;
    problem = null;
    onChanged();
  }

  Future<void> _commit(
    RealLabelProbeSnapshot s,
    String token,
    bool another,
  ) async {
    busy = true;
    error = null;
    problem = null;
    _blockedKey = _key(s);
    _pending = s;
    _attemptId = token;
    _pendingAnother = another;
    if (!_disposed) onChanged();
    CaptureParcel? saved;
    try {
      await beforeSave?.call(token);
      saved = await store.assign(
        snapshot: s,
        loadId: loadId,
        attemptId: token,
        anotherParcel: another,
      );
      count = await store.count(loadId);
      lastSaved = saved;
      lastSnapshot = s;
      _savedKey = _key(s);
      if (s.pieceKey != null) _knownPieces.add((s.operatorEvidence.brand!.id, s.pieceKey!));
      _pending = null;
      _attemptId = null;
    } on CaptureAssignmentException catch (e) {
      _pending = null;
      _attemptId = null;
      if (e.problem == CaptureAssignmentProblem.duplicatePiece && s.pieceKey != null) {
        _knownPieces.add((s.operatorEvidence.brand!.id, s.pieceKey!));
      }
      problem = e.problem;
      error = e.message;
      saved = null;
    } catch (_) {
      // Keep the same attempt for retry, including when the commit succeeded
      // but loading its count failed. Idempotency prevents a second parcel.
      error = 'No se pudo completar el guardado. Reintenta antes de seguir.';
      saved = null;
    } finally {
      busy = false;
      if (!_disposed) onChanged();
    }
    if (saved != null && !_disposed) onSaved?.call(saved, s);
  }

  void dispose() {
    _disposed = true;
  }
}
