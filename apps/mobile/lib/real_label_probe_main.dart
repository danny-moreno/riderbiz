import 'theme/riderbiz_more_menu.dart';
import 'theme/riderbiz_logo.dart';
import 'package:riderbiz_mobile/theme/riderbiz_gradient_surfaces.dart';
import 'dart:async';
import 'dart:io';

import 'features/label_models/label_model.dart';
import 'features/label_models/dhl_connect_address_guide.dart';
import 'features/label_models/dhl_connect_zone_reader.dart';
import 'features/label_models/label_model_engine.dart';
import 'features/label_models/label_models_screen.dart';
import 'features/label_models/template_nv21_input.dart';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import 'theme/riderbiz_header.dart';

import 'theme/riderbiz_action_spacing.dart';

import 'theme/riderbiz_theme.dart';
import 'package:flutter/services.dart';

import 'features/label_ocr/label_ocr_session.dart';
import 'features/label_ocr/real_label_probe.dart';
import 'features/label_ocr/real_label_probe_session.dart';
import 'features/label_ocr/street_fix_dialog.dart';
import 'features/postal/address_pattern.dart' show addressPattern, doubtfulFloor, streetWithFloor;
import 'features/postal/street_rule_e.dart' show ruleEDistance, splitStreetType;
import 'features/workspace/stop_position_screen.dart'
    show StopCandidate, automaticStopCorrection, findStopCandidates, locateWrittenStopDetailed,
        streetListCovers, streetProposalsFromMap;
import 'features/workspace/cartociudad_geocoder.dart' show deducePostcode;
import 'features/label_ocr/ocr_light_control.dart';
import 'features/label_ocr/riderbiz_motion.dart';
import 'features/label_ocr/mlkit_label_text_recognizer.dart';
import 'features/label_ocr/ocr_text_observation.dart';
import 'features/label_ocr/saved_reading_strip.dart';
import 'features/label_ocr/ambient_light_sensor.dart';
import 'features/postal/street_directory.dart';
import 'features/label_ocr/container_change_panel.dart';
import 'features/label_ocr/dhl_connect_spatial_block.dart';
import 'features/label_ocr/ocr_frame_selection_window.dart';
import 'features/label_ocr/label_capture_layout.dart';
import 'features/label_ocr/guided_recipient_geometry.dart';
import 'features/label_ocr/guided_recipient_overlay.dart';
import 'features/label_ocr/guided_recipient_reader.dart';
import 'features/label_ocr/guided_recipient_input.dart' show guidedContextLongSide;
import 'features/label_ocr/text_tracking.dart';
import 'features/label_ocr/likely_operator.dart';
import 'features/label_ocr/likely_operator_dialog.dart';
import 'features/label_ocr/text_tracking_overlay.dart';
import 'features/label_ocr/box_motion_tracker.dart';
import 'features/label_ocr/amazon_model_01.dart';
import 'features/label_ocr/ocr_capture_pacing.dart';
import 'features/label_ocr/ocr_image_quality.dart';
import 'features/label_ocr/ocr_fast_input.dart';
import 'features/label_ocr/ocr_light_policy.dart';
import 'features/operator_identification/operator_evidence.dart';
import 'features/operator_identification/visual_logo_detector.dart';
import 'features/operator_identification/visual_logo_catalog.dart';
import 'features/label_ocr/ocr_small_text_input.dart';
import 'features/label_ocr/ocr_small_text_policy.dart';
import 'features/postal/postal_navarra_catalog.dart';
import 'features/postal/postal_route_context.dart';
import 'features/postal/postal_route_editor.dart';
import 'features/postal/postal_resolver.dart';
import 'features/postal/persistent_postal_scope.dart';
import 'data/local/capture_assignment_database.dart';
import 'features/capture_assignment/capture_assignment_store.dart';
import 'features/capture_assignment/capture_assignment_controller.dart';
import 'features/capture_assignment/capture_assignment_screens.dart';
import 'features/label_ocr/animated_zone_badge.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const enabled = bool.fromEnvironment('ENABLE_REAL_OCR_PROBE');
  const routeJson = String.fromEnvironment('RIDERBIZ_POSTAL_ROUTE');
  PostalRouteContext? initialRoute;
  var routeError = false;
  if (enabled && Platform.isAndroid) {
    try {
      initialRoute = routeJson.isEmpty
          ? PostalRouteContext(countryCode: 'ES')
          : PostalRouteContext.fromJson(
              routeJson,
              riderbizNavarraPostalCatalog,
            );
    } on FormatException {
      routeError = true;
    }
  }
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: riderBizTheme(),
      darkTheme: riderBizTheme(brightness: Brightness.dark),
      home: enabled && Platform.isAndroid && !routeError
          ? LabelModelsHost(
              builder: (models, persistModels) => PersistentPostalScope(
                initial: initialRoute,
                builder: (context, catalog, profile, save) =>
                    RealLabelOcrProbeScreen(
                      postalCatalog: catalog,
                      initialPostalRoute: profile,
                      onPostalRouteChanged: save,
                      labelModels: models,
                      onLabelModelsChanged: persistModels,
                    ),
              ),
            )
          : const Scaffold(
              body: Center(
                child: Text(
                  'La prueba requiere Android y un perfil postal compatible. Revisa la configuración antes de abrir la cámara.',
                ),
              ),
            ),
    ),
  );
}

const _readerNavy = Color(0xFF141A28);
const _readerSurface = Color(0xFF191F2D);
const _readerRow = Color(0xFF292F3D);
const _readerLine = Color(0xFF444B59);
const _readerMuted = Color(0xFFDFE3ED);
const _readerLime = Color(0xFFC1F019);
const _readerAqua = Color(0xFF21E2DC);

class ReaderHeader extends StatelessWidget {
  const ReaderHeader({required this.leading, required this.operatorValue, required this.count, super.key});
  final Widget leading, operatorValue;
  final int count;

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(color: _readerMuted, fontSize: 13);
    const value = TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700);
    if (MediaQuery.sizeOf(context).height < 440 || MediaQuery.textScalerOf(context).scale(16) >= 28) {
      return Material(color: _readerNavy, child: SafeArea(bottom: false,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [leading,
            Expanded(child: DefaultTextStyle(style: value, child: operatorValue)),
            const SizedBox(width: 12), Text('$count', semanticsLabel: '$count paquetes', style: value),
          ]))));
    }
    return Material(color: _readerNavy, child: SafeArea(bottom: false,
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [leading, const SizedBox(width: 4),
            const RiderBizLogo(width: 156, height: 42, backgroundColor: _readerNavy)]),
          const Text('Lectura de paquetes', style: TextStyle(color: Colors.white,
            fontSize: 24, fontWeight: FontWeight.w700, height: 1.15)),
          const SizedBox(height: 8),
          IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Operador', style: label),
              DefaultTextStyle(style: value, child: operatorValue),
            ])),
            const VerticalDivider(width: 26, thickness: 1, color: _readerLine),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Paquetes', style: label),
              Text(count == 1 ? '1 paquete' : '$count paquetes', style: value),
            ])),
          ])),
        ]))),
    );
  }
}

class _PausedCameraCorners extends CustomPainter {
  const _PausedCameraCorners();
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 96 || size.height < 96) return;
    final rect = Rect.fromLTRB(size.width * .11, size.height * .05,
        size.width * .89, size.height * .92);
    final border = RRect.fromRectAndRadius(rect, const Radius.circular(12));
    final paint = Paint()..color = _readerAqua..style = PaintingStyle.stroke..strokeWidth = 3;
    for (final corner in [rect.topLeft, rect.topRight, rect.bottomLeft, rect.bottomRight]) {
      canvas.save();
      canvas.clipRect(Rect.fromCenter(center: corner, width: 54, height: 54));
      canvas.drawRRect(border, paint);
      canvas.restore();
    }
  }
  @override
  bool shouldRepaint(_PausedCameraCorners oldDelegate) => false;
}

/// Container change question (Danny, 24-25/11/2026): due 90 s after the last
/// saved package, counted on the wall clock, also while RiderBiz is minimized.
bool containerQuestionDue(DateTime? lastSaved, DateTime now,
    {Duration idle = const Duration(seconds: 90)}) =>
    lastSaved != null && now.difference(lastSaved) >= idle;

/// One choice of locality per street and portal (spacing and type aside).
String zoneStreetKey(String street) {
  final p = addressPattern(street);
  return '${splitStreetType(p.name).name.replaceAll(RegExp(r'[^A-Z0-9]'), '')}|${p.portal.toUpperCase()}';
}

/// Same delivery point read twice: same portal and street at most 2 letters
/// apart (the postcode is compared by the caller).
bool sameNearAddress(String read, String saved) {
  final a = addressPattern(read), b = addressPattern(saved);
  return a.portal.isNotEmpty && a.portal.toUpperCase() == b.portal.toUpperCase() &&
      ruleEDistance(a.name, b.name) <= 2;
}

/// Whether this frame shows that the saved label has left the camera: no
/// address field at all, or a different package code (tests 24/11/2026).
bool labelLeftFrame(Map<String, String>? fields, String? piece, String? savedPiece,
    {String? operator, String? savedOperator}) {
  final noAddress = fields == null ||
      !const ['DIRECCION', 'CP', 'LOCALIDAD'].any(fields.containsKey);
  return noAddress || (piece != null && savedPiece != null && piece != savedPiece) ||
      // Same address, another operator on the label: it is another package.
      (operator != null && savedOperator != null && operator != savedOperator);
}

/// The registered operator a clearly read label belongs to, or null when the
/// operator is not registered or the label fits more than one (two DHL
/// networks). Rule set by Danny on 24/11/2026.
String? registeredOperatorFor(List<({String id, String name})> operators, String name, String id) {
  final matches = operators.where((o) =>
      CaptureAssignmentController.sameCarrier(o.name, name) ||
      CaptureAssignmentController.sameCarrier(o.name, id)).toList();
  return matches.length == 1 ? matches.single.id : null;
}

class OperatorMismatchDialog extends StatefulWidget {
  const OperatorMismatchDialog({
    required this.selected, required this.detected, required this.detectedId,
    required this.operators, required this.onSelect, this.headerBottom = 0, this.onAddOperator, super.key,
  });
  final double headerBottom;
  /// Opens the new-operator form for a carrier that is not among the rider's
  /// operators; true once it is saved and selected for this reading.
  final Future<bool> Function(String suggestedName)? onAddOperator;
  final String selected, detected, detectedId;
  final List<({String id, String name})> operators;
  final Future<void> Function(String id) onSelect;

  @override
  State<OperatorMismatchDialog> createState() => _OperatorMismatchDialogState();
}

class _OperatorMismatchDialogState extends State<OperatorMismatchDialog> {
  bool _saving = false, _failed = false, _expanded = false;

  Future<void> _add() async {
    final add = widget.onAddOperator;
    if (_saving || add == null) return;
    setState(() { _saving = true; _failed = false; });
    try {
      final added = await add(widget.detected);
      if (!mounted) return;
      if (added) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _saving = false);
      }
    } catch (_) {
      if (mounted) setState(() { _saving = false; _failed = true; });
    }
  }

  Future<void> _select(String id) async {
    if (_saving) return;
    setState(() { _saving = true; _failed = false; });
    try {
      await widget.onSelect(id);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() { _saving = false; _failed = true; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final matches = widget.operators.where((operator) {
      return CaptureAssignmentController.sameCarrier(operator.name, widget.detected) ||
          CaptureAssignmentController.sameCarrier(operator.name, widget.detectedId);
    }).toList();
    const bold = TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700);
    const radius = BorderRadius.all(Radius.circular(9));
    Widget detail(String label, String name) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: Row(children: [
        Expanded(flex: 3, child: Text(label, style: const TextStyle(color: _readerMuted))),
        Expanded(flex: 2, child: Text(name, style: bold)),
      ]),
    );
    final manual = widget.operators.isNotEmpty;
    final panel = Material(color: _readerSurface, borderRadius: radius, elevation: 5,
      child: Padding(padding: const EdgeInsets.all(16), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Row(children: [
            Icon(Icons.warning_rounded, color: Color(0xFFFFB800), size: 29),
            SizedBox(width: 8),
            Expanded(child: Text('Operador distinto', style: TextStyle(
              color: Colors.white, fontSize: 22, height: 1.15, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 6),
          Text(matches.isEmpty && widget.onAddOperator != null
              ? '${widget.detected} no está en tus operadores. Añádelo para registrar este paquete.'
              : CaptureAssignmentController.operatorMismatchMessage,
            style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.22)),
          const SizedBox(height: 12),
          Material(color: _readerRow, borderRadius: radius, child: Column(children: [
            detail('Seleccionado', widget.selected),
            const Divider(color: _readerLine, height: 1),
            detail('En la etiqueta', widget.detected),
          ])),
          if (matches.length == 1) ...[
            const SizedBox(height: 12),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: _readerLime,
              foregroundColor: Colors.black, minimumSize: const Size(0, 46),
              shape: const RoundedRectangleBorder(borderRadius: radius),
              textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              onPressed: _saving ? null : () => _select(matches.single.id),
              child: Text('Usar ${matches.single.name} y continuar', textAlign: TextAlign.center)),
          ],
          if (matches.isEmpty && widget.onAddOperator != null) ...[
            const SizedBox(height: 12),
            FilledButton(key: const Key('mismatch-add-operator'), style: FilledButton.styleFrom(
              backgroundColor: _readerLime, foregroundColor: Colors.black, minimumSize: const Size(0, 46),
              shape: const RoundedRectangleBorder(borderRadius: radius),
              textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              onPressed: _saving ? null : _add,
              child: Text('Añadir ${widget.detected}', textAlign: TextAlign.center)),
          ],
          if (manual) ...[
            const SizedBox(height: 8),
            OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: Colors.white,
              minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 14),
              side: const BorderSide(color: _readerMuted),
              shape: const RoundedRectangleBorder(borderRadius: radius)),
              onPressed: _saving ? null : () => setState(() => _expanded = !_expanded),
              child: Row(children: [const Expanded(child: Text('Elegir otro operador')),
                Icon(_expanded ? Icons.expand_less : Icons.expand_more)])),
            if (_expanded) Material(color: _readerRow,
              shape: const RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: _readerLine)),
              clipBehavior: Clip.antiAlias, child: Column(children: [
                for (var i = 0; i < widget.operators.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: _readerLine),
                  InkWell(onTap: _saving ? null : () => _select(widget.operators[i].id),
                    child: Container(constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(widget.operators[i].name, style: bold))),
                ],
              ])),
          ],
          if (_failed) const Padding(padding: EdgeInsets.only(top: 8),
            child: Text('No se pudo guardar el operador. Vuelve a seleccionarlo.',
              style: TextStyle(color: Colors.white))),
          if (matches.isEmpty)
            TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false),
              child: const Text('Volver al lector', style: TextStyle(color: _readerMuted))),
        ])));
    return PopScope(canPop: !_saving, child: Material(type: MaterialType.transparency,
      child: LayoutBuilder(builder: (context, viewport) {
        Widget card(double offset) => Padding(
          padding: EdgeInsets.fromLTRB(20, offset, 20, 16 + MediaQuery.paddingOf(context).bottom),
          child: Align(alignment: Alignment.topCenter, child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420), child: panel)));
        return Padding(padding: EdgeInsets.only(top: widget.headerBottom.clamp(0.0, viewport.maxHeight).toDouble()),
          child: LayoutBuilder(builder: (context, bounds) =>
            Stack(fit: StackFit.expand, children: [
              const IgnorePointer(child: CustomPaint(painter: _PausedCameraCorners())),
              SingleChildScrollView(child: card(bounds.maxHeight < 440 ? 8 : bounds.maxHeight * .18)),
            ])));
      })));
  }
}

class CaptureCompletionDialog extends StatefulWidget {
  const CaptureCompletionDialog({required this.capture, required this.catalog, required this.route, super.key});
  final RealLabelProbeSnapshot capture;
  final PostalCatalog catalog;
  final PostalRouteContext route;

  @override
  State<CaptureCompletionDialog> createState() => _CaptureCompletionDialogState();
}

class _CaptureCompletionDialogState extends State<CaptureCompletionDialog> {
  final _input = <String, String>{};
  bool _checkPostal = false;
  String? _error;

  void _confirm() {
    try {
      final completed = widget.capture.complete(_input, widget.catalog, widget.route,
          reviewPostalPair: _checkPostal);
      Navigator.of(context).pop(completed);
    } on FormatException catch (error) {
      setState(() {
        _error = error.message;
        if (error.message == RealLabelProbeSnapshot.postalMismatch) _checkPostal = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final capture = widget.capture;
    final editable = capture.completionFields.toSet();
    if (_checkPostal) editable.addAll(['CP', 'LOCALIDAD']);
    final labels = {
      ...RealLabelProbeSnapshot.addressLabels,
      if (capture.amazonModel01Confirmed) RealLabelProbeSnapshot.amazonDigits: 'Cuatro cifras del bulto',
    };
    final street = capture.invalidStreet;
    return AlertDialog(
      title: Text(street ? 'Revisar dirección' : 'Completar lectura'),
      scrollable: true,
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(capture.operatorEvidence.label!),
        if (street) ...[
          const SizedBox(height: 8),
          Text('Error en la etiqueta, no en la lectura: la dirección impresa no trae una calle válida con '
              'número de portal: «${capture.draft.fields['DIRECCION'] ?? ''}». '
              'Escribe la dirección correcta para poder calcular la ruta.', key: const Key('street-alert-text')),
        ],
        for (final item in labels.entries)
          Padding(padding: const EdgeInsets.only(top: 10), child: Builder(builder: (_) {
            final key = item.key;
            final value = key == RealLabelProbeSnapshot.amazonDigits ? capture.amazonPieceSuffix : capture.draft.fields[key];
            if (!editable.contains(key)) return Text('${item.value} · ${value ?? ''}');
            final digits = key == 'CP' || key == RealLabelProbeSnapshot.amazonDigits;
            return TextFormField(
              key: ValueKey(key), initialValue: _input[key] ?? value ?? '',
              decoration: InputDecoration(labelText: item.value),
              keyboardType: digits ? TextInputType.number : TextInputType.streetAddress,
              inputFormatters: digits ? [FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(key == 'CP' ? 5 : 4)] : [LengthLimitingTextInputFormatter(160)],
              onChanged: (text) => _input[key] = text,
            );
          })),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 10),
            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Volver al escáner')),
        FilledButton(onPressed: _confirm, child: const Text('Confirmar lectura')),
      ],
    );
  }
}

class RealLabelOcrProbeScreen extends StatefulWidget {
  const RealLabelOcrProbeScreen({
    super.key,
    this.initialPostalRoute,
    this.onPostalRouteChanged,
    this.postalCatalog,
    this.labelModels = const [],
    this.onLabelModelsChanged,
    this.assignmentStore,
    this.onLoadFinished,
    this.zoneColorOf,
    this.placementOf,
    this.beforeCaptureSaved,
    this.selectedOperator,
    this.selectedOperatorId,
    this.operatorSelectorBuilder,
    this.operators = const [],
    this.onSelectOperator,
    this.onAddOperator,
    this.initialLightMode,
    this.soundEnabled = true,
    this.hapticEnabled = true,
    this.readingTrailing,
  });
  final PostalRouteContext? initialPostalRoute;
  final CaptureAssignmentStore? assignmentStore;
  final Future<void> Function()? onLoadFinished;
  /// Colour of a load zone in its configuration, by zone name.
  final Color? Function(String zoneName)? zoneColorOf;
  /// RB-RUTA-040 P2: books the stop ID of a saved label and announces where
  /// it goes in the van; returns the line shown under the camera.
  final Future<String?> Function(CaptureParcel parcel)? placementOf;
  /// RB-RUTA-041: the observations icon of the «Leído» strip.
  final Widget Function(CaptureParcel parcel)? readingTrailing;
  final Future<void> Function(String captureId)? beforeCaptureSaved;
  final String? Function()? selectedOperator;
  final String? selectedOperatorId;
  final Widget Function(bool busy)? operatorSelectorBuilder;
  final List<({String id, String name})> operators;
  final Future<void> Function(String id)? onSelectOperator;
  final Future<bool> Function(String suggestedName)? onAddOperator;
  final OcrLightMode? initialLightMode;
  final bool soundEnabled, hapticEnabled;

  /// The editor awaits the commit before activating a different OCR scope.
  final Future<void> Function(PostalRouteContext)? onPostalRouteChanged;
  final PostalCatalog? postalCatalog;
  final List<LearnedLabelModel> labelModels;
  final Future<void> Function(List<LearnedLabelModel>)? onLabelModelsChanged;

  @override
  State<RealLabelOcrProbeScreen> createState() =>
      _RealLabelOcrProbeScreenState();
}

class _RealLabelOcrProbeScreenState extends State<RealLabelOcrProbeScreen>
    with WidgetsBindingObserver {
  late final RealLabelProbeSession<LabelOcrFrame> _session;
  MlKitLabelTextRecognizer? _contextRecognizer;
  // Zone search, phase 1 (approved by Danny, 24/11/2026): once the operator
  // of the label in front is confirmed, the rest of the label (logo and code)
  // is read only every other frame; the frame in between reuses that reading
  // and costs only the address pass. Never two reused frames in a row, so a
  // saved reading always has a fresh one next to it.
  static const _contextReuse = bool.fromEnvironment('OCR_CONTEXT_REUSE', defaultValue: true);
  ({OcrTextObservation obs, int width, int height, int rotation})? _contextCache;
  bool _contextSettled = false, _reusedLast = false;
  late PostalRouteContext _postalRoute;
  late final PostalCatalog _postalCatalog;
  bool _editingPostalRoute = false;
  bool _editingModels = false;
  bool _editingAssignments = false;
  bool _mismatchDialogOpen = false;
  bool _completing = false;
  int _completionEpoch = 0;
  final _partialTracker = IncompleteCapturePrompt();
  RealLabelProbeSnapshot? _partialOffer;
  String? _streetAlertKey;
  bool _labelLeftSinceSave = true;
  String? _savedPiece, _savedOperator;
  int _savedAtMs = -1;
  String? _savedPostcode;
  // Postcodes deduced in the background for labels printed without one, per
  // street and printed place. The reading never waits for the lookup.
  final _postcodes = <String, ({String cp, String locality})?>{};

  ({String cp, String locality})? _postcodeHint(String street, String locality, String province) {
    final key = '${normalizePostalName(street)}|${normalizePostalName(locality)}|$province';
    if (_postcodes.containsKey(key)) return _postcodes[key];
    // Faint print changes a letter of the street in almost every frame. A
    // postcode already found for the same printed number and place, with a
    // street that differs only by OCR noise, is reused at once instead of
    // waiting for a new lookup per spelling.
    final parts = key.split('|');
    for (final entry in _postcodes.entries) {
      final found = entry.value;
      if (found == null) continue;
      final other = entry.key.split('|');
      if (other.length == parts.length && other[1] == parts[1] && other[2] == parts[2] &&
          _nearStreet(other[0], parts[0])) {
        return found;
      }
    }
    _postcodes[key] = null;
    unawaited(deducePostcode(street, locality: locality, province: province).then((found) {
      if (_disposed) return;
      if (_ocrDiagnostics) debugPrint('REAL_POSTCODE_LOOKUP found=${found != null}');
      if (found != null) {
        _postcodes[key] = found;
      } else {
        // No answer (no network or no single match): try again a little later.
        Future<void>.delayed(const Duration(seconds: 8), () => _postcodes.remove(key));
      }
    }));
    return null;
  }
  static bool _nearStreet(String a, String b) {
    if (a.replaceAll(RegExp(r'[^0-9]'), '') != b.replaceAll(RegExp(r'[^0-9]'), '')) return false;
    final longest = a.length > b.length ? a.length : b.length;
    if (longest < 6 || (a.length - b.length).abs() > longest ~/ 4) return false;
    var previous = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final current = List<int>.filled(b.length + 1, i);
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        current[j] = [previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost].reduce((x, y) => x < y ? x : y);
      }
      previous = current;
    }
    return previous[b.length] <= longest ~/ 5;
  }
  String? _warnedBrand, _warnedAddress;
  final _readerHeaderKey = GlobalKey();
  String? _dialogCarrier;
  bool _resumeMatchingCarrier() => _mismatchDialogOpen && _dialogCarrier != null &&
      CaptureAssignmentController.sameCarrier(widget.selectedOperator?.call() ?? '', _dialogCarrier!);
  late final CaptureAssignmentStore _assignmentStore;
  CaptureAssignmentController? _assignments;
  List<CaptureZoneDefinition> _zones = const [];
  bool _assignmentReady = false;
  String? _assignmentLoadError;
  CaptureParcel? _zoneNoticeParcel, _confirmationParcel;
  String? _placementLine;
  Timer? _savedNoticeTimer;
  // Container change (Danny, 24/11/2026): 90 s without saving a package
  // asks whether the rider goes on with the same operator.
  // ignore: unused_field
  static const _containerIdle = Duration(seconds: 90);
  static const _containerQuestion = bool.fromEnvironment('CONTAINER_PROMPT', defaultValue: true);
  Timer? _containerTimer;
  DateTime? _lastSavedAt;
  bool _containerPrompt = false;
  final Map<String, int> _operatorUses = {};

  late List<LearnedLabelModel> _models;
  LogoLumaImage? _teachingSample;
  final _modelTracker = LabelModelTracker();
  int _modelGeneration = 0;
  bool _generalNext = false;
  static const _labelModelsEnabled = bool.fromEnvironment(
    'OCR_LABEL_MODELS',
    defaultValue: true,
  );
  RealLabelProbeSnapshot? _reviewDraft;
  CaptureParcel? _reviewParcel;
  CameraController? _camera;
  Future<void> _cameraQueue = Future<void>.value();
  final Stopwatch _frameClock = Stopwatch()..start();
  int _nextFrameAt = 0;
  String? _cameraError;
  bool _active = true;
  bool _disposed = false;
  int? _finishedCount;
  static const _ocrDiagnostics = bool.fromEnvironment('OCR_DIAGNOSTICS');
  static const _guidedRecipientEnabled = bool.fromEnvironment('OCR_GUIDED_RECIPIENT');
  GuidedRecipientGeometry? _guidedView;
  static const _visualOperators = bool.fromEnvironment(
    'OCR_VISUAL_OPERATORS',
    defaultValue: true,
  );
  bool _configuringLabelCamera = false;
  static const _directFrames = bool.fromEnvironment('OCR_DIRECT_FRAMES');
  static const _highDetail = bool.fromEnvironment('OCR_HIGH_DETAIL');
  static const _smallText = bool.fromEnvironment('OCR_SMALL_TEXT');
  final _smallTextPolicy = OcrSmallTextPolicy();
  final _smallTextVariants = OcrVariantSchedule();
  static const _fastCapture = bool.fromEnvironment('OCR_FAST_CAPTURE');
  static const _capturePacing = OcrCapturePacing(fastCapture: _fastCapture);
  static const _enhanceLuma = bool.fromEnvironment('OCR_ENHANCE_LUMA');
  static const _fastInput = bool.fromEnvironment('OCR_FAST_INPUT');
  final _inputSchedule = OcrInputSchedule();
  static const _autoLight = bool.fromEnvironment(
    'OCR_AUTO_LIGHT',
    defaultValue: true,
  );
  final _qualitySchedule = OcrVariantSchedule();
  final _lightPolicy = OcrLightPolicy();
  final _ambientLight = AmbientLightSensor();
  StreetDirectory? _streetDirectory;
  final Map<String, String> _zoneChoice = {};
  String? _zoneAskedFor;
  int _zoneDoubtSince = -1;

  List<String> _zonePostcodesFor(String street) {
    final dir = _streetDirectory;
    if (dir == null || _zones.isEmpty) return const [];
    // The rider's zones: every postcode of the load zones.
    final cps = {for (final z in _zones) for (final k in z.placeKeys) k.split(':')[1]};
    return dir.postcodesFor(street, cps);
  }

  /// Danny, 01/12/2026: the same street and portal in several of the rider's
  /// zones and no postcode legible on the label after a short grace: a window
  /// shows the localities to choose from. One choice per street and portal.
  void _askZoneIfNeeded(RealLabelProbeSnapshot snapshot) {
    final street = snapshot.draft.fields['DIRECCION']?.trim() ?? '';
    final key = zoneStreetKey(street);
    if (snapshot.draft.hasAddress || street.isEmpty || addressPattern(street).portal.isEmpty ||
        _zoneChoice.containsKey(key) || _zoneAskedFor == key || _completing || _mismatchDialogOpen) {
      if (snapshot.draft.hasAddress) _zoneDoubtSince = -1;
      return;
    }
    final cps = _zonePostcodesFor(street);
    if (cps.length < 2) return;
    final now = _frameClock.elapsedMilliseconds;
    if (_zoneDoubtSince < 0) _zoneDoubtSince = now;
    if (now - _zoneDoubtSince < 1200) return; // a printed postcode decides first
    _zoneAskedFor = key;
    unawaited(_askZone(key, cps));
  }

  Future<void> _askZone(String key, List<String> cps) async {
    final options = [
      for (final cp in cps)
        (cp: cp, place: _postalCatalog.lookup('ES', cp)
            .where((p) => _zones.any((z) => z.placeKeys.contains(capturePlaceKey(p)))).firstOrNull),
    ];
    setState(() => _completing = true);
    try {
      final chosen = await _timedDialog('zone_choice', showDialog<String>(
        context: context, barrierDismissible: false,
        builder: (dialog) => AlertDialog(
          key: const Key('zone-choice'),
          title: const Text('¿De qué localidad es?'),
          content: const Text('Esta calle y portal están en varias de tus zonas de reparto.'),
          actions: [
            for (final o in options)
              FilledButton(
                key: Key('zone-choice-${o.cp}'),
                onPressed: () => Navigator.pop(dialog, o.cp),
                child: Text('${o.cp} ${o.place?.locality ?? ''}'.trim()),
              ),
            TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Volver al escáner')),
          ],
        ),
      ));
      if (chosen != null) _zoneChoice[key] = chosen;
    } finally {
      if (mounted && !_disposed) {
        _zoneDoubtSince = -1;
        setState(() => _completing = false);
      }
    }
  }
  static const _useAmbientLight = bool.fromEnvironment('AMBIENT_LIGHT', defaultValue: true);
  // Test aid (Danny, 27/11/2026): live ambient light and image brightness on
  // the reader, to fix the torch range with real lights. Metadata only.
  static const _lightDebug = bool.fromEnvironment('LIGHT_DEBUG');
  /// Outlines over the text being read and the three reading dots (Danny,
  /// 01/12/2026). Drawing only: no extra OCR pass.
  static const _textTracking = bool.fromEnvironment('TEXT_TRACKING', defaultValue: true);
  List<TextMark> _textMarks = const [];
  Timer? _textMarksTimer;
  // Follows the label between OCR frames so the outlines move with it.
  final _motion = BoxMotionTracker();
  final _motionFrame = ValueNotifier<int>(0);
  int _ocrFrameSeq = 0;
  void _trackMotion(CameraImage image, CameraController camera) {
    final view = _guidedView;
    if (view == null || image.format.group != ImageFormatGroup.nv21 || image.planes.length != 1) return;
    final orientation = switch (camera.value.deviceOrientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    final rotation = (camera.description.sensorOrientation - orientation + 360) % 360;
    final region = view.regionFor(width: image.width, height: image.height, frameRotation: rotation);
    if (region == null) return;
    final plane = image.planes.single;
    final watch = Stopwatch()..start();
    _motionFrame.value = _motion.track(plane.bytes, width: image.width, height: image.height,
        rowStride: plane.bytesPerRow, rotation: rotation, region: region);
    // Cost of following, so it can be checked it never slows the reading.
    if (_ocrDiagnostics && _motion.sequence % 100 == 0) {
      debugPrint('REAL_TRACK_COST us=${watch.elapsedMicroseconds}');
    }
  }
  void _showMarks(List<TextMark> marks) {
    if (!_textTracking || !mounted || _disposed) return;
    _textMarksTimer?.cancel();
    // Outlines follow the frames; one that is not seen again fades out.
    _textMarksTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted && !_disposed && _textMarks.isNotEmpty) setState(() => _textMarks = const []);
    });
    setState(() => _textMarks = marks);
  }
  int? _lastLuma70;
  int _lightDebugAt = 0;
  Future<void> _lightQueue = Future<void>.value();
  OcrLightMode _lightMode = OcrLightMode.auto;
  bool _autoLightDesired = false;
  bool _torchOn = false;
  bool _lightUnavailable = false;
  bool? _lightTarget;
  bool _preparingFrame = false;
  int _qualityGeneration = 0;
  int _qualitySamples = 0;
  bool _frameMetricsWritten = false;
  final _frameSelection = OcrFrameSelectionWindow();
  Timer? _frameSelectionTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _containerTimer = Timer.periodic(const Duration(seconds: 5), (_) => _checkContainerIdle());
    unawaited(_ambientLight.start());
    unawaited(StreetDirectory.load('31').then((d) => _streetDirectory = d, onError: (_) => null));
    _postalCatalog = widget.postalCatalog ?? riderbizNavarraPostalCatalog;
    _postalRoute =
        widget.initialPostalRoute ?? PostalRouteContext(countryCode: 'ES');
    _postalRoute.validate(_postalCatalog);
    _models = List.unmodifiable(widget.labelModels);
    _assignmentStore =
        widget.assignmentStore ??
        CaptureAssignmentStore(
          database: CaptureAssignmentDatabase(),
          catalog: _postalCatalog,
        );
    final recognizer = MlKitLabelTextRecognizer();
    _session = RealLabelProbeSession<LabelOcrFrame>(
      recognizeText: (frame) => _smallText
          ? _recognizeSmallText(recognizer, frame)
          : recognizer.recognize(frame),
      recognizeTemplateText: _labelModelsEnabled || _guidedRecipientEnabled
          ? (frame) => _recognizeWithModels(recognizer, frame)
          : null,
      closePort: () async {
        await recognizer.close();
        await _contextRecognizer?.close();
      },
      clearFrame: (frame) => frame.clear(),
      rotationOf: (frame) => frame.rotation,
      nowMilliseconds: () => _frameClock.elapsedMilliseconds,
      onChanged: () {
        if (mounted && !_disposed) {
          // A frame without a route address means the saved label left the
          // frame: from then on showing it again is a real «ya leído».
          // Test 24/11/2026: a frame that only lost the CP of the same label
          // counted as «the label left» (GLS saved twice). Requiring two empty
          // frames then blocked the next Amazon of the same address when the
          // labels were swapped quickly. The label has left when a frame has
          // no address field at all, or when a different package code is read.
          final latest = _session.latest;
          final seen = latest?.operatorEvidence;
          _contextSettled = latest != null && latest.operatorRepeated &&
              seen != null && seen.isKnown && !seen.conflict;
          if (labelLeftFrame(latest?.draft.fields, latest?.pieceKey, _savedPiece,
                  operator: seen != null && seen.isKnown && !seen.conflict ? seen.brand?.id : null,
                  savedOperator: _savedOperator) && !_labelLeftSinceSave) {
            _labelLeftSinceSave = true;
            _session.forgetCarrier();
            _contextCache = null;
            _contextSettled = false;
            _noOperatorSince = -1;
            _detailLabel = false;
            _clearBrandsSeen();
            _zoneAskedFor = null;
            _zoneDoubtSince = -1;
              unawaited(_refocus(const Offset(.5, .5), 'next_label'));
          }
          setState(() {});
          if (!_editingAssignments &&
              !_editingPostalRoute &&
              !_editingModels &&
              _active &&
              _finishedCount == null) {
            _observeReading();
          }
        }
      },
      onDiagnostic: _ocrDiagnostics ? (line) => debugPrint(line) : null,
      detectLogos: _visualOperators ? _detectOperatorLogos : null,
      operatorDiagnostics: true,
      postalCatalog: _postalCatalog,
      countryCode: _postalRoute.countryCode,
      routePlaceIds: _postalRoute.placeIds,
      postcodeHint: _postcodeHint,
      zonePostcodes: (street) {
        final cps = _zonePostcodesFor(street);
        // The rider already chose the locality of this street (Danny,
        // 01/12/2026): that postcode completes the reading.
        final chosen = _zoneChoice[zoneStreetKey(street)];
        return chosen != null && cps.contains(chosen) ? [chosen] : cps;
      },
      selectedOperator: () => widget.selectedOperator?.call(),
    );
    if (_ocrDiagnostics) {
      debugPrint(
        'REAL_OPERATOR_SETTINGS enabled=$_visualOperators catalog=$visualLogoCatalogVersion small_text=$_smallText',
      );
    }
    unawaited(_loadAssignments());
  }

  void _clearReading() {
    _completionEpoch++;
    _contextCache = null;
    _contextSettled = false;
    _noOperatorSince = -1;
    _detailLabel = false;
    _clearBrandsSeen();
    _matrixWindow = null;
    _confirmationBurstUsed = false;
    _partialTracker.clear();
    _partialOffer = null;
    _session.clear();
  }

  // Map check per read address: started on the confirmed reading, answered
  // in the background; at most 3 s of waiting before the reading goes on.
  static const _mapBudgetMs = 3000;
  final _mapChecks = <String, _MapCheck>{};
  String _mapKey(RealLabelProbeSnapshot s) => normalizePostalName(
      '${s.draft.fields['DIRECCION'] ?? ''}|${s.draft.fields['CP'] ?? ''}').replaceAll(RegExp(r'[^A-Z0-9|]'), '');

  _MapGate _mapGate(RealLabelProbeSnapshot s) {
    final key = _mapKey(s);
    final now = _frameClock.elapsedMilliseconds;
    final check = _mapChecks.putIfAbsent(key, () {
      final started = _MapCheck(now)..snapshot = s;
      unawaited(_runMapCheck(s, started));
      return started;
    });
    if (check.done) {
      if (check.found != false) return _MapGate.save;
      if (!check.candidatesDone) {
        if (!check.searching) {
          check.searching = true;
          unawaited(_findCandidates(s, check).then((_) { if (mounted && !_disposed) _observeReading(); }));
        }
        return now - check.startedAt < _mapBudgetMs + 2500 ? _MapGate.wait : _MapGate.save;
      }
      // A single candidate without doubt is corrected by RiderBiz itself when
      // the reading ends, marked and undoable (RB-DIR-001): no notice now.
      if (check.auto != null) return _MapGate.save;
      return check.asked ? _MapGate.save : _MapGate.correct;
    }
    return now - check.startedAt < _mapBudgetMs ? _MapGate.wait : _MapGate.save;
  }

  Future<void> _runMapCheck(RealLabelProbeSnapshot s, _MapCheck check) async {
    final read = (address: s.draft.fields['DIRECCION']?.trim() ?? '', cp: s.draft.fields['CP']?.trim() ?? '',
        locality: s.draft.fields['LOCALIDAD']?.trim() ?? '');
    // Test 02/12/2026: 8 of 11 map checks took 1-1.4 s and the save waited
    // for them. Street and portal found in the offline street directory
    // (CartoCiudad) for the read postcode confirm the address at once, as
    // approved on 01/12/2026; only the rest go to the map.
    final directory = _streetDirectory;
    if (directory != null && read.cp.isNotEmpty && read.address.isNotEmpty &&
        directory.postcodesFor(read.address, [read.cp]).contains(read.cp)) {
      check.found = true;
      check.exact = true;
      check.done = true;
      if (_ocrDiagnostics) debugPrint('REAL_MAP_CHECK found=true source=callejero ms=0');
      return;
    }
    // Test 02/12/2026: most map checks were misreads of one letter that rule
    // E accepted after 1-1.5 s on the map. The same rule on the offline
    // street list of the read postcode decides at once; the reading is then
    // saved and corrected at the end like any rule E match.
    final local = directory != null && read.cp.isNotEmpty ? directory.ruleEStreet(read.address, read.cp) : null;
    if (local != null) {
      check.found = true;
      // Verified like a rule E match on the map: the reading is saved
      // without waiting for the camera to repeat it (test 02/12/2026:
      // Correos Express waited 6 s for an identical second frame).
      check.byStreetList = true;
      check.done = true;
      if (_ocrDiagnostics) debugPrint('REAL_MAP_CHECK found=true source=callejero_rule_e ms=0');
      return;
    }
    try {
      final located = await locateWrittenStopDetailed(read, 'ES').timeout(const Duration(milliseconds: _mapBudgetMs));
      if (located != null) {
        check.found = true;
        check.exact = !located.approximate;
      } else {
        check.found = false;
        // Rule E (ADR-012) decides on the candidates of the read postcode:
        // a misread letter is accepted at once when one street leaves no doubt.
        await _findCandidates(s, check);
      }
    } catch (_) {
      check.found = null; // unknown: never blocks; the end of the reading checks again
    }
    check.done = true;
    if (_ocrDiagnostics) {
      debugPrint('REAL_MAP_CHECK found=${check.found} candidates=${check.candidates.length} '
          'auto=${check.auto != null} ms=${_frameClock.elapsedMilliseconds - check.startedAt}');
    }
    if (mounted && !_disposed) _observeReading();
  }

  Future<void> _findCandidates(RealLabelProbeSnapshot s, _MapCheck check) async {
    final read = (address: s.draft.fields['DIRECCION']?.trim() ?? '', cp: s.draft.fields['CP']?.trim() ?? '',
        locality: s.draft.fields['LOCALIDAD']?.trim() ?? '');
    try {
      check.candidates = await findStopCandidates(read, 'ES').timeout(const Duration(milliseconds: 2500));
      check.auto = automaticStopCorrection(check.candidates,
          streetListCovers: streetListCovers(read.cp, 'ES'), read: read.address, cp: read.cp,
          diagnostic: _ocrDiagnostics ? debugPrint : null)?.address;
    } catch (_) {}
    check.candidatesDone = true;
  }

  // Focus (Danny, 23/11/2026): the camera asks for focus again on the
  // reading box when it sees text but cannot read the address for 0,8 s
  // (once per label), when the next label comes in, and where the rider taps.
  static const _focusAssist = bool.fromEnvironment('OCR_FOCUS_ASSIST', defaultValue: true);
  /// Zone notice kept until the next confirmed reading, in its zone colour.
  static const _zoneBadgePersistent =
      bool.fromEnvironment('ZONE_BADGE_PERSISTENT', defaultValue: true);
  int _lastFocusAt = -10000;
  int? _blurSince;
  bool _autoRefocusUsed = false;
  Future<void> _refocus([Offset point = const Offset(.5, .5), String reason = 'auto']) async {
    final camera = _camera;
    final now = _frameClock.elapsedMilliseconds;
    if (!_focusAssist || camera == null || !camera.value.isInitialized ||
        (reason == 'auto' && (_autoRefocusUsed || now - _lastFocusAt < 1500))) {
      return;
    }
    // Test 24/11/2026: repeated automatic refocus every 2-3 s kept blurring
    // the frame. Only one automatic refocus per label; taps are unlimited.
    if (reason == 'auto') _autoRefocusUsed = true;
    // Focus review 27/11/2026: a focus point holds the lens for 5 s (CameraX
    // auto-cancel). Set when the previous label left, it focused on whatever
    // was behind and kept the next label blurred. When a label leaves, the
    // camera goes back to continuous focus instead; a point is only set when
    // a label is in front (automatic once per label, or the rider's tap).
    final release = reason == 'next_label';
    if (release) {
      _autoRefocusUsed = false;
    } else {
      _lastFocusAt = now;
    }
    try {
      if (camera.value.focusPointSupported) await camera.setFocusPoint(release ? null : point);
      if (camera.value.exposurePointSupported) await camera.setExposurePoint(release ? null : point);
      if (_ocrDiagnostics) debugPrint('REAL_OCR_REFOCUS reason=$reason');
    } on CameraException {
      // Focus is a help, never a blocker.
    }
  }

  void _watchFocus(RealLabelProbeSnapshot snapshot) {
    final now = _frameClock.elapsedMilliseconds;
    final sees = snapshot.draft.rawText.trim().isNotEmpty;
    if (sees && !snapshot.draft.hasAddress) {
      _blurSince ??= now;
      if (now - _blurSince! >= 800) {
        _blurSince = now;
        unawaited(_refocus());
      }
    } else {
      _blurSince = null;
    }
  }

  String? _askedFloorFor;

  RealLabelProbeSnapshot _withFloorChoice(RealLabelProbeSnapshot snapshot, String shown, String choice) {
    final street = snapshot.draft.fields['DIRECCION'] ?? '';
    if (_ocrDiagnostics) debugPrint('REAL_FLOOR_CONFIRMED kept=${choice == shown}');
    return choice == shown ? snapshot : snapshot.withStreetText(streetWithFloor(street, choice));
  }

  void _checkContainerIdle() {
    if (!_containerQuestion || !mounted || _disposed || !_active || _containerPrompt ||
        widget.selectedOperator?.call() == null) {
      return;
    }
    if (containerQuestionDue(_lastSavedAt, DateTime.now())) {
      if (_ocrDiagnostics) debugPrint('REAL_CONTAINER_PROMPT shown=true');
      setState(() => _containerPrompt = true);
    }
  }

  void _keepContainer() {
    if (_ocrDiagnostics) debugPrint('REAL_CONTAINER_PROMPT answer=keep');
    setState(() {
      _containerPrompt = false;
      _lastSavedAt = DateTime.now();
    });
  }

  Future<void> _changeContainer(String operatorId) async {
    final select = widget.onSelectOperator;
    if (select == null) return;
    if (_ocrDiagnostics) debugPrint('REAL_CONTAINER_PROMPT answer=change');
    await select(operatorId);
    if (!mounted || _disposed) return;
    setState(() {
      _containerPrompt = false;
      _lastSavedAt = DateTime.now();
    });
  }

  /// Diagnostic (metadata only): which window paused the reader and how long.
  Future<T?> _timedDialog<T>(String kind, Future<T?> dialog) async {
    final from = _frameClock.elapsedMilliseconds;
    if (_ocrDiagnostics) debugPrint('REAL_DIALOG kind=$kind shown=true');
    try {
      return await dialog;
    } finally {
      if (_ocrDiagnostics) {
        debugPrint('REAL_DIALOG kind=$kind closed_ms=${_frameClock.elapsedMilliseconds - from}');
      }
    }
  }

  Future<String?> _askFloor(String shown, String alternative) => _timedDialog('floor', showDialog<String>(
    context: context, barrierDismissible: false, builder: (dialog) => AlertDialog(
      key: const Key('confirm-floor'),
      title: const Text('Revisa el piso'),
      content: Text('En la etiqueta, ¿pone $shown o $alternative?'),
      actions: [
        OutlinedButton(key: const Key('confirm-floor-read'), onPressed: () => Navigator.pop(dialog, shown), child: Text(shown)),
        FilledButton(key: const Key('confirm-floor-alternative'), onPressed: () => Navigator.pop(dialog, alternative),
            child: Text(alternative)),
      ],
    )));

  /// Every save path (also after confirming the operator) asks a doubtful
  /// floor first: «10» is never saved as certain without the rider's tap.
  Future<void> _saveCheckingFloor(CaptureAssignmentController assignments, RealLabelProbeSnapshot snapshot) async {
    final floor = addressPattern(snapshot.draft.fields['DIRECCION'] ?? '').floor;
    final alternative = doubtfulFloor(floor);
    if (alternative != null && mounted && !_disposed) {
      _askedFloorFor = _mapKey(snapshot);
      final shown = floor.trim().toUpperCase();
      final choice = await _askFloor(shown, alternative);
      if (choice == null || !mounted || _disposed || !_active) return;
      snapshot = _withFloorChoice(snapshot, shown, choice);
    }
    await assignments.observe(snapshot);
  }
  Future<void> _confirmFloor(RealLabelProbeSnapshot snapshot, String read, String alternative) async {
    final assignments = _assignments;
    if (assignments == null || _completing) return;
    setState(() => _completing = true);
    try {
      final shown = read.trim().toUpperCase();
      final choice = await _askFloor(shown, alternative);
      if (choice == null || !mounted || _disposed || !_active) return;
      await assignments.observe(_withFloorChoice(snapshot, shown, choice));
    } finally {
      if (mounted && !_disposed) {
        _clearReading();
        _nextFrameAt = 0;
        setState(() => _completing = false);
      }
    }
  }

  String? _askedAnotherFor;
  Future<void> _askAnother(RealLabelProbeSnapshot snapshot) async {
    final assignments = _assignments;
    if (assignments == null || _completing) return;
    setState(() => _completing = true);
    try {
      final another = await _timedDialog('same_data', showDialog<bool>(context: context, barrierDismissible: false, builder: (dialog) => AlertDialog(
        key: const Key('register-another'),
        title: const Text('Ya hay un paquete con estos datos'),
        content: Text('${snapshot.operatorEvidence.label ?? 'Mismo operador'} · misma dirección. ¿Es otro paquete?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Es el mismo')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Otro paquete')),
        ],
      )));
      if (another == true && mounted && !_disposed && _active && assignments.canRegisterAnother(snapshot)) {
        await assignments.registerAnother(snapshot);
      } else if (another == false && mounted && !_disposed) {
        // «Es el mismo» (test 24/11/2026): the label in front is the saved
        // one; until it leaves, its readings are never offered again (no
        // second «Corrige dirección» for a misread street of that label).
        _labelLeftSinceSave = false;
        _savedOperator = snapshot.operatorEvidence.brand?.id ?? _savedOperator;
        _savedPostcode = snapshot.draft.fields['CP']?.trim() ?? _savedPostcode;
      }
    } finally {
      if (mounted && !_disposed) {
        _clearReading();
        _nextFrameAt = 0;
        setState(() => _completing = false);
      }
    }
  }

  /// Labels corrected by hand in this load, as printed (no recipient data:
  /// operator, postcode and street line only, kept in memory).
  final List<({String? operator, String cp, String street})> _correctedLabels = [];
  String? _askedOperatorFor;
  int _noOperatorSince = -1;
  static const _contextDetail = bool.fromEnvironment('OCR_CONTEXT_DETAIL', defaultValue: true);
  static const _contextDetailSide = 1280;
  bool _detailLabel = false;
  /// Operators this label showed in any frame (even once), for the question.
  // Test 02/12/2026: counted over the whole label, an Amazon seen before
  // the next label was recognised as having left stayed and blocked a GLS
  // for 50 s. Only the last few seconds count.
  final Map<String, List<int>> _brandSeenAt = {};
  Map<String, int> _recentBrands(int windowMs) {
    final now = _frameClock.elapsedMilliseconds;
    return {
      for (final e in _brandSeenAt.entries)
        if (e.value.where((t) => now - t <= windowMs).isNotEmpty)
          e.key: e.value.where((t) => now - t <= windowMs).length,
    };
  }
  void _clearBrandsSeen() => _brandSeenAt.clear();
  RealLabelProbeSnapshot? _lastCounted;
  String? _keepLabelBrand;
  Future<void> _saveLabelOperator(RealLabelProbeSnapshot snapshot, ({String id, String name}) operator) async {
    final assignments = _assignments;
    final evidence = OperatorEvidence.fromSelected(operator.name);
    if (assignments == null || _completing || evidence == null) return;
    setState(() => _completing = true);
    try {
      final select = widget.onSelectOperator;
      if (operator.id.isNotEmpty && operator.id != widget.selectedOperatorId && select != null) {
        await select(operator.id);
      }
      if (mounted && !_disposed && _active) {
        await _saveCheckingFloor(assignments, snapshot.withChosenOperator(evidence));
      }
    } finally {
      if (mounted && !_disposed) {
        _clearReading();
        _nextFrameAt = 0;
        setState(() => _completing = false);
      }
    }
  }

  Future<void> _confirmChosenOperator(RealLabelProbeSnapshot snapshot, OperatorEvidence chosen) async {
    final assignments = _assignments;
    if (assignments == null || _completing) return;
    setState(() => _completing = true);
    try {
      // Danny, 02/12/2026: only the most likely operator is offered (what
      // this label showed, else the container being filled); the rest stay
      // one tap away under «Otro operador». Replaces the one-button-per-
      // operator question of 01/12/2026.
      final registered = widget.operators.isNotEmpty
          ? widget.operators
          : [(id: '', name: chosen.brand!.name)];
      final recent = _recentBrands(5000);
      final likely = mostLikelyOperator(registered, seenOnLabel: recent,
          selectedId: widget.selectedOperatorId, uses: _operatorUses)!;
      if (_ocrDiagnostics) {
        debugPrint('REAL_OPERATOR_LIKELY seen_on_label=${recent.isNotEmpty} '
            'is_container=${likely.id == widget.selectedOperatorId}');
      }
      final others = registered.where((o) => o.id != likely.id).toList();
      final picked = await _timedDialog('chosen_operator', showDialog<({String id, String name})>(
        context: context, barrierDismissible: false,
        builder: (dialog) => LikelyOperatorDialog(likely: likely, others: others,
            onPick: (o) => Navigator.pop(dialog, o), onBack: () => Navigator.pop(dialog)),
      ));
      if (picked != null && mounted && !_disposed && _active) {
        final select = widget.onSelectOperator;
        if (picked.id.isNotEmpty && picked.id != widget.selectedOperatorId && select != null) {
          await select(picked.id);
        }
        final evidence = OperatorEvidence.fromSelected(picked.name) ?? chosen;
        if (_ocrDiagnostics) debugPrint('REAL_OPERATOR_SELECTED brand=${evidence.brand!.id} confirmed=true');
        if (mounted && !_disposed && _active) {
          await _saveCheckingFloor(assignments, snapshot.withChosenOperator(evidence));
        }
      }
    } finally {
      if (mounted && !_disposed) {
        _clearReading();
        _nextFrameAt = 0;
        setState(() => _completing = false);
      }
    }
  }

  Future<void> _correctNotFound(RealLabelProbeSnapshot snapshot) async {
    final check = _mapChecks[_mapKey(snapshot)];
    if (check == null || check.asked) return;
    check.asked = true;
    await _completePartial(snapshot.withStreetNotFound(), force: true,
        mapProposals: [for (final c in check.candidates) c.address]);
  }

  Future<void> _completePartial(RealLabelProbeSnapshot offer, {bool force = false,
      List<String>? mapProposals}) async {
    final assignments = _assignments;
    if (!mounted || _disposed || _completing || _mismatchDialogOpen || assignments == null ||
        assignments.busy || assignments.needsRetry || (!force && !identical(_session.latest, offer)) ||
        assignments.operatorIssue(offer) != null) {
      return;
    }
    final operatorId = widget.selectedOperatorId;
    setState(() => _completing = true);
    _qualityGeneration++;
    _discardFrameSelection();
    _clearReading();
    final epoch = _completionEpoch;
    // Test 02/12/2026: the DHL with its misprinted street was read again
    // while lying on the table, the correction opened again and the rider
    // filled it in: a duplicate package with another stop ID (A-02). A
    // label already corrected in this load (same operator, postcode, portal
    // and a street at most two letters away as printed) asks first.
    final rawStreet = offer.draft.fields['DIRECCION']?.trim() ?? '';
    final rawCp = offer.draft.fields['CP']?.trim() ?? '';
    final brandId = offer.operatorEvidence.brand?.id;
    final corrected = _correctedLabels.any((c) => c.operator == brandId && c.cp == rawCp &&
        (c.street == rawStreet || sameNearAddress(rawStreet, c.street)));
    if (corrected) {
      if (_ocrDiagnostics) debugPrint('REAL_COMPLETION already_corrected=true');
      final another = await _timedDialog('same_data', showDialog<bool>(context: context, barrierDismissible: false,
          builder: (dialog) => AlertDialog(
            key: const Key('already-corrected'),
            title: const Text('Esta etiqueta ya se corrigió'),
            content: Text('${offer.operatorEvidence.label ?? 'Mismo operador'} · misma dirección impresa. ¿Es otro paquete?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Es el mismo')),
              FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Otro paquete')),
            ],
          )));
      if (another != true) {
        if (mounted && !_disposed) {
          _labelLeftSinceSave = false;
          _savedOperator = brandId ?? _savedOperator;
          _savedPostcode = rawCp;
          _nextFrameAt = 0;
          setState(() => _completing = false);
        }
        return;
      }
    }
    try {
      final streetFix = (offer.invalidStreet || offer.streetNotFound) && offer.completionFields.length == 1;
      if (_ocrDiagnostics) {
        debugPrint('REAL_COMPLETION invalid_street=${offer.invalidStreet} street_not_found=${offer.streetNotFound} '
            'fields=${offer.completionFields.length} accepted=${offer.accepted}');
      }
      final printed = offer.draft.fields['DIRECCION']?.trim() ?? '';
      final cp = offer.draft.fields['CP']?.trim() ?? '';
      final proposals = <String>[];
      // Proposals come only from this label: map matches of the printed
      // street inside the read postcode. A label printed without a street
      // name (only the locality) gets none: RiderBiz cannot know the street
      // until the rider writes it. Nothing is carried from earlier labels.
      final locality = offer.draft.fields['LOCALIDAD'] ?? '';
      Set<String> words(String v) => normalizePostalName(v).split(RegExp(r'[^A-Z]+'))
          .where((w) => w.length >= 3).toSet();
      const streetTypes = {'CALLE', 'AVENIDA', 'AVDA', 'PLAZA', 'PASEO', 'CAMINO', 'CARRETERA', 'CTRA', 'RONDA', 'TRAVESIA'};
      final hasStreetName = words(printed).difference(words(locality)).difference(streetTypes).isNotEmpty;
      if (mapProposals != null) {
        proposals.addAll(mapProposals.take(3));
      } else if (streetFix && hasStreetName) {
        for (final p in await streetProposalsFromMap(printed, cp, locality)) {
          if (!proposals.contains(p) && proposals.length < 3) proposals.add(p);
        }
        if (!mounted || _disposed || epoch != _completionEpoch) return;
      }
      if (!mounted) return;
      final completed = await _timedDialog('complete_data', showDialog<RealLabelProbeSnapshot>(
          context: context, barrierDismissible: false,
          builder: (_) => streetFix
              ? StreetFixDialog(capture: offer, catalog: _postalCatalog, route: _postalRoute, proposals: proposals)
              : CaptureCompletionDialog(capture: offer, catalog: _postalCatalog, route: _postalRoute)));
      if (!mounted || _disposed || completed == null || epoch != _completionEpoch || !_active ||
          operatorId != widget.selectedOperatorId || !identical(assignments, _assignments) ||
          assignments.operatorIssue(completed) != null) {
        return;
      }
      if (assignments.isKnownPiece(completed)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Paquete ya leído')));
        return;
      }
      _correctedLabels.add((operator: brandId, cp: rawCp, street: rawStreet));
      await assignments.observe(completed);
      if (mounted && !_disposed && assignments.canRegisterAnother(completed) &&
          !identical(assignments.lastSnapshot, completed) && epoch == _completionEpoch) {
        final another = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
          title: const Text('Ya hay un paquete con estos datos'),
          content: const Text('Comprueba si la etiqueta corresponde a otro bulto.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Volver al escáner')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Registrar otro bulto')),
          ],
        ));
        if (another == true && mounted && !_disposed && _active && epoch == _completionEpoch &&
            assignments.operatorIssue(completed) == null) {
          await assignments.registerAnother(completed);
        }
      }
    } finally {
      if (mounted && !_disposed) {
        _clearReading();
        _nextFrameAt = 0;
        setState(() => _completing = false);
      }
    }
  }

  void _observeReading() {
    final assignments = _assignments;
    final observed = _session.latest;
    if (observed == null) {
      _partialOffer = null;
      _partialTracker.clear();
      return;
    }
    var snapshot = observed;
    _watchFocus(observed);
    _askZoneIfNeeded(observed);
    // Operators this label showed, counted once per camera frame (test
    // 02/12/2026: counted later, frames that stopped earlier were missed and
    // the question said nothing was seen).
    if (!identical(observed, _lastCounted)) {
      _lastCounted = observed;
      final seenBrand = observed.operatorEvidence.brand?.id;
      // The label just saved, still under the camera, never counts for the next.
      final savedStillThere = !_labelLeftSinceSave && seenBrand == _savedOperator;
      if (seenBrand != null && !observed.operatorEvidence.conflict && !savedStillThere &&
          observed.operatorEvidence.source != OperatorEvidenceSource.selected) {
        final times = _brandSeenAt[seenBrand] ??= [];
        times.add(_frameClock.elapsedMilliseconds);
        if (times.length > 12) times.removeAt(0);
      }
    }
    if (assignments == null || _completing || _mismatchDialogOpen ||
        assignments.busy || assignments.needsRetry || _finishingLoad) {
      return;
    }
    // Admit the next fresh camera frame immediately once there is something to corroborate.
    if (_directFrames && _fastCapture && !_confirmationBurstUsed &&
        snapshot.operatorEvidence.isKnown && !snapshot.operatorEvidence.conflict &&
        (snapshot.draft.hasAddress || snapshot.readingPiece) &&
        (!snapshot.confirmed || !snapshot.operatorRepeated || snapshot.readingPiece)) {
      _confirmationBurstUsed = true;
      _nextFrameAt = 0;
    }
    // The label just saved stays under the camera for a moment and another
    // frame may read it with a different letter: that is the same package,
    // never a new one. Until a frame without an address shows the label has
    // left, a reading with the same postcode is not saved again.
    // Test 24/11/2026: a misread CP of the saved GLS still in front opened a
    // false «Corrige dirección»; the same operator also counts as the same label.
    final sameOperator = snapshot.operatorEvidence.isKnown &&
        snapshot.operatorEvidence.brand?.id == _savedOperator;
    // Test 27/11/2026: the CTT just saved was read again while the rider
    // took it away (one empty frame in between) and asked «¿Es otro
    // paquete?». Riders take 50-70 s per package, so for 4 s after a save a
    // reading of the same address (postcode, portal, street at most 2 letters
    // apart), operator and code is the same label.
    final justSaved = _savedAtMs >= 0 && _frameClock.elapsedMilliseconds - _savedAtMs < 4000;
    final seen = snapshot.operatorEvidence;
    final savedStreet = _zoneNoticeParcel?.street;
    final nearSaved = savedStreet != null &&
        snapshot.draft.fields['CP']?.trim() == _savedPostcode &&
        sameNearAddress(snapshot.draft.fields['DIRECCION'] ?? '', savedStreet);
    if ((!_labelLeftSinceSave && (snapshot.draft.fields['CP']?.trim() == _savedPostcode || sameOperator)) ||
        (justSaved && nearSaved && !labelLeftFrame(snapshot.draft.fields, snapshot.pieceKey, _savedPiece,
            operator: seen.isKnown && !seen.conflict ? seen.brand?.id : null, savedOperator: _savedOperator))) {
      if (_ocrDiagnostics && snapshot.accepted) debugPrint('REAL_OCR_BLOCKED reason=label_still_in_frame');
      return;
    }
    // A complete reading not yet repeated by the camera is checked on the map
    // at once; an exact match of street and portal in the read postcode
    // confirms it without waiting for a second identical frame.
    // The operator is not needed for this check: a label whose operator is
    // not visible is confirmed by the map and then asked with one tap.
    if (!snapshot.confirmed && snapshot.draft.hasAddress && !snapshot.invalidStreet &&
        !snapshot.draft.ambiguous && !snapshot.operatorEvidence.conflict && _confirmationParcel == null &&
        (!_labelLeftSinceSave ? snapshot.draft.fields['CP']?.trim() != _savedPostcode : true)) {
      final key = _mapKey(snapshot);
      final check = _mapChecks[key];
      final now = _frameClock.elapsedMilliseconds;
      // A reading of this same label (same postcode and digits, last 3 s)
      // that the map already verified exactly: that verified reading is
      // saved, without waiting for the camera to read it the same way again.
      String digits(RealLabelProbeSnapshot r) =>
          '${r.draft.fields['CP']?.trim()}|${(r.draft.fields['DIRECCION'] ?? '').replaceAll(RegExp(r'[^0-9]'), '')}';
      final verified = _mapChecks.values.where((c) => c.done && (c.exact || c.auto != null || c.byStreetList) && c.snapshot != null &&
          now - c.startedAt <= 5000 && digits(c.snapshot!) == digits(snapshot)).firstOrNull;
      if (verified != null) {
        if (_ocrDiagnostics) debugPrint('REAL_MAP_CHECK result=confirmed_by_map');
        snapshot = snapshot.confirmedByMapWith(verified.snapshot!);
      } else if (check == null && _mapChecks.values.where((c) => !c.done).length < 2) {
        final started = _MapCheck(now)..snapshot = snapshot;
        _mapChecks[key] = started;
        unawaited(_runMapCheck(snapshot, started));
      }
    }
    // The label shows no operator at all on a confirmed address: the rider
    // confirms the chosen operator with one tap (never applied silently: a
    // label of another operator must not be counted for the chosen one).
    // Test 24/11/2026: Ecoscooting was seen in two frames inside the grace
    // and the question still came. Any operator seen restarts the grace.
    if (snapshot.operatorEvidence.isKnown) _noOperatorSince = -1;
    // While the container question is open, a label that shows no operator
    // waits for the answer: it is never saved with the previous container's.
    if (_containerPrompt && !snapshot.operatorEvidence.isKnown) return;
    if (snapshot.confirmed && snapshot.draft.hasAddress && !snapshot.invalidStreet &&
        !snapshot.operatorEvidence.isKnown && !snapshot.operatorEvidence.conflict &&
        _confirmationParcel == null && _askedOperatorFor != _mapKey(snapshot)) {
      final chosen = OperatorEvidence.fromSelected(widget.selectedOperator?.call());
      // A short grace (1.2 s) first: small logos often appear in the next frames.
      final now = _frameClock.elapsedMilliseconds;
      // Test 24/11/2026 (Correos Express, 14 s): the grace was tied to the
      // exact read street, and each slightly different spelling restarted
      // it. It now runs per label: from the first confirmed reading without
      // operator until the label leaves or an operator is seen.
      if (_noOperatorSince < 0) _noOperatorSince = now;
      // Test 02/12/2026: Correos Express was read in two frames, lost in
      // the next ones and then asked. One operator seen in two frames of
      // this label, and no other, is this label's operator: no question.
      final recentSeen = _recentBrands(4000);
      // An Amazon without its 2D code read is not saved this way: without the
      // code, a second Amazon for the same address asked «same package?».
      final labelOperator = recentSeen.length == 1 && recentSeen.values.single >= 2 &&
              !(recentSeen.keys.single == 'amazon' && snapshot.pieceKey == null)
          ? widget.operators.where((o) =>
              OperatorEvidence.fromSelected(o.name)?.brand?.id == recentSeen.keys.single).firstOrNull
          : null;
      if (labelOperator != null) {
        _askedOperatorFor = _mapKey(snapshot);
        if (_ocrDiagnostics) debugPrint('REAL_OPERATOR_FROM_LABEL brand=${recentSeen.keys.single}');
        unawaited(_saveLabelOperator(snapshot, labelOperator));
        return;
      }
      // From now on this label's context image is taken in detail.
      if (_contextDetail && !_detailLabel) {
        _detailLabel = true;
        if (_ocrDiagnostics) debugPrint('REAL_CONTEXT_DETAIL on=true');
      }
      if (chosen != null && now - _noOperatorSince >= 1200) {
        _askedOperatorFor = _mapKey(snapshot);
        unawaited(_confirmChosenOperator(snapshot, chosen));
        return;
      }
    }
    final issue = assignments.operatorIssue(snapshot);
    final allowCompletion = issue == null && _confirmationParcel == null && widget.selectedOperator != null;
    _partialOffer = _partialTracker.observe(allowCompletion ? snapshot : null, _frameClock.elapsedMilliseconds)
        ? snapshot : null;
    // A street printed without its name or portal cannot be routed: the rider
    // corrects it now, with the label in hand, for every operator. Once per
    // read address, so «Volver al escáner» does not reopen it in a loop.
    // Test 02/12/2026: a CTT whose street the street list had just
    // confirmed opened the correction on one later frame that read it badly.
    // A label whose street was confirmed in the last 2.5 s (same postcode
    // and the same numbers)
    // is not sent to the correction by one bad frame.
    String digitsOf(RealLabelProbeSnapshot r) =>
        '${r.draft.fields['CP']?.trim()}|${(r.draft.fields['DIRECCION'] ?? '').replaceAll(RegExp(r'[^0-9]'), '')}';
    final digitsNow = digitsOf(snapshot);
    final streetJustConfirmed = _mapChecks.values.any((c) => c.done && c.found == true &&
        c.snapshot != null && digitsOf(c.snapshot!) == digitsNow &&
        _frameClock.elapsedMilliseconds - c.startedAt <= 2500);
    if (allowCompletion && snapshot.confirmed && snapshot.invalidStreet && !streetJustConfirmed &&
        snapshot.completionFields.contains('DIRECCION') &&
        _streetAlertKey != snapshot.draft.addressKey) {
      _streetAlertKey = snapshot.draft.addressKey;
      unawaited(_completePartial(snapshot));
      return;
    }
    // The address is checked on the map while the label is still in hand
    // (Danny, 22/11/2026): RiderBiz tries to solve it by itself within the
    // reading (2-4 s); only if it cannot, the correction with its matches
    // opens at once. A slow or unavailable map never blocks the reading.
    if (issue == null && snapshot.accepted && snapshot.operatorRepeated && _confirmationParcel == null) {
      final gate = _mapGate(snapshot);
      if (gate == _MapGate.wait) return;
      if (gate == _MapGate.correct) {
        unawaited(_correctNotFound(snapshot));
        return;
      }
    }
    if (issue == CaptureAssignmentController.operatorMismatchMessage) {
      final brand = snapshot.operatorEvidence.brand!.id;
      final address = snapshot.accepted ? snapshot.draft.addressKey : null;
      if (_warnedBrand != brand ||
          (address != null && _warnedAddress != null && _warnedAddress != address)) {
        _warnedBrand = brand;
        _warnedAddress = address;
        unawaited(_showMismatch(snapshot));
      } else {
        _warnedAddress ??= address;
      }
      return;
    }
    if (issue == null && snapshot.operatorRepeated) {
      _warnedBrand = null;
      _warnedAddress = null;
    }
    // A doubtful floor («10» that may be «1D»): the rider picks it with one
    // tap now, with the label in hand; it is never saved as certain.
    if (snapshot.accepted && assignments.operatorIssue(snapshot) == null && _confirmationParcel == null) {
      final street = snapshot.draft.fields['DIRECCION'] ?? '';
      final floor = addressPattern(street).floor;
      final alternative = doubtfulFloor(floor);
      if (alternative != null && _askedFloorFor != _mapKey(snapshot)) {
        _askedFloorFor = _mapKey(snapshot);
        unawaited(_confirmFloor(snapshot, floor, alternative));
        return;
      }
    }
    // Same address and operator as a package already read, but the label in
    // front of the camera is a new one (the previous label left the frame):
    // it may be a second package for the same person. The rider decides with
    // one tap; it is never merged silently nor added silently.
    if (_labelLeftSinceSave && assignments.canRegisterAnother(snapshot) &&
        _askedAnotherFor != _mapKey(snapshot) && _confirmationParcel == null) {
      _askedAnotherFor = _mapKey(snapshot);
      unawaited(_askAnother(snapshot));
      return;
    }
    unawaited(assignments.observe(snapshot));
  }

  Future<void> _showMismatch(RealLabelProbeSnapshot snapshot) async {
    final brand = snapshot.operatorEvidence.brand;
    final select = widget.onSelectOperator;
    if (brand == null || select == null) return;
    if (_mismatchDialogOpen || !mounted || _disposed) return;
    _dialogCarrier = CaptureAssignmentController.carrierKey(brand.id);
    setState(() => _mismatchDialogOpen = true);
    _qualityGeneration++;
    _discardFrameSelection();
    try {
      // Rule set by Danny (24/11/2026): a clearly read operator the rider has
      // registered is taken without asking (multi-operator route). Only an
      // operator that is not registered, or an ambiguous one (two DHL
      // networks), opens the window and its new-operator flow.
      final registered = registeredOperatorFor(widget.operators, brand.name, brand.id);
      var auto = false;
      if (registered != null && snapshot.operatorRepeated) {
        try {
          await select(registered);
          auto = true;
          if (_ocrDiagnostics) debugPrint('REAL_OPERATOR_AUTO brand=${brand.id}');
        } catch (_) {
          auto = false;
        }
      }
      if (!mounted || _disposed) return;
      final header = _readerHeaderKey.currentContext?.findRenderObject() as RenderBox?;
      final overlay = Navigator.of(context, rootNavigator: true).overlay?.context.findRenderObject() as RenderBox?;
      final headerBottom = header != null && overlay != null
          ? header.localToGlobal(Offset(0, header.size.height), ancestor: overlay).dy : 0.0;
      final changed = auto ? true : await _timedDialog('operator_mismatch', showDialog<bool>(
        context: context,
        barrierDismissible: false,
        useSafeArea: false,
        barrierColor: Colors.transparent,
        builder: (_) => OperatorMismatchDialog(
          headerBottom: headerBottom,
          selected: widget.selectedOperator?.call() ?? '—', detected: brand.name,
          detectedId: brand.id, operators: widget.operators, onSelect: select,
          onAddOperator: widget.onAddOperator,
        ),
      ));
      if (mounted && !_disposed && changed == true) {
        final matches = _resumeMatchingCarrier();
        if (!matches) {
          _clearReading();
        }
        // Test 02/12/2026: Correos Express was read, the container switched
        // to it by itself, and then «No veo bien el operador» asked for it:
        // the switch had cleared what this label showed. The operator just
        // read on this label stays known for it (seen twice: no question).
        if (auto) _keepLabelBrand = brand.id;
        _nextFrameAt = 0;
        _warnedBrand = null;
        _warnedAddress = null;
        final assignments = _assignments;
        if (assignments != null && assignments.needsRetry &&
            assignments.operatorIssue(assignments.pendingSnapshot!) == null) {
          await assignments.retry();
        } else if (matches && _active && assignments != null &&
            // Test 02/12/2026: an Ecoscooting read and switched to by itself
            // was never saved, because newer frames had arrived during the
            // switch; the rider took the label away. The reading that made
            // the switch is saved.
            (auto || identical(_session.latest, snapshot)) && snapshot.accepted) {
          // The selection applies to the verified capture that opened this dialog.
          // Incomplete captures resume on the next camera frame.
          await assignments.observe(snapshot);
        }
      }
    } finally {
      final keep = _keepLabelBrand;
      if (keep != null) {
        _keepLabelBrand = null;
        final now = _frameClock.elapsedMilliseconds;
        _brandSeenAt
          ..clear()
          ..[keep] = [now, now];
      }
      if (mounted && !_disposed) {
        _dialogCarrier = null;
        setState(() => _mismatchDialogOpen = false);
      }
    }
  }

  @override
  void didUpdateWidget(covariant RealLabelOcrProbeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedOperatorId != widget.selectedOperatorId) {
      // A manual (or automatic) operator change answers the question.
      _containerPrompt = false;
      _lastSavedAt = _lastSavedAt == null ? null : DateTime.now();
      _warnedBrand = null;
      _warnedAddress = null;
      if (!_resumeMatchingCarrier()) _clearReading();
      _confirmationParcel = null;
      _zoneNoticeParcel = null;
    }
  }

  Future<void> _loadAssignments() async {
    try {
      final load = await _assignmentStore.activeLoad();
      final zones = await _assignmentStore.zones();
      final count = await _assignmentStore.count(load.id);
      final knownPieces = await _assignmentStore.knownPieces(load.id);
      // Danny, 25/11/2026: the 90 s also run while RiderBiz is minimized
      // (the rider reads with the operator's app at the same time). If
      // Android closed the app meanwhile, the last saved package of the load
      // gives the time back. Only a timestamp: no camera in the background.
      final parcels = count > 0 ? await _assignmentStore.parcels(load.id) : const <CaptureParcel>[];
      if (!mounted || _disposed) return;
      if (_lastSavedAt == null && parcels.isNotEmpty) {
        _lastSavedAt = parcels.map((p) => p.capturedAt).reduce((a, b) => a.isAfter(b) ? a : b);
      }
      _assignments?.dispose();
      _assignments = CaptureAssignmentController(
        store: _assignmentStore,
        loadId: load.id,
        count: count,
        knownPieces: knownPieces,
        onChanged: () {
          if (mounted && !_disposed) setState(() {});
        },
        beforeSave: widget.beforeCaptureSaved,
        selectedOperator: widget.selectedOperator,
        onDiagnostic: _ocrDiagnostics ? debugPrint : null,
        onSaved: (parcel, snapshot) {
          if (!mounted || _disposed) return;
          final first = snapshot.firstMatchingFrameAt;
          if (_ocrDiagnostics && first != null) {
            debugPrint('REAL_OCR_SAVED first_matching_frame_to_save_ms=${_frameClock.elapsedMilliseconds - first} '
                'lux=${_ambientLight.lux?.round()} luma70=$_lastLuma70 torch=$_torchOn');
          }
          _savedPiece = snapshot.pieceKey;
          _savedAtMs = _frameClock.elapsedMilliseconds;
          _lastSavedAt = DateTime.now();
          _containerPrompt = false;
          final usedId = widget.selectedOperatorId;
          if (usedId != null && snapshot.operatorEvidence.brand != null) {
            _operatorUses[usedId] = (_operatorUses[usedId] ?? 0) + 1;
          }
          _savedOperator = snapshot.operatorEvidence.brand?.id;
          if (_ocrDiagnostics) {
            debugPrint('REAL_OCR_SAVED_OPERATOR brand=${snapshot.operatorEvidence.brand?.id} '
                'source=${snapshot.operatorEvidence.source?.name} origin=${snapshot.operatorEvidence.via != null}');
          }
          if (widget.soundEnabled) {
            unawaited(SystemSound.play(SystemSoundType.click));
          }
          if (widget.hapticEnabled) unawaited(HapticFeedback.lightImpact());
          _clearReading();
          _nextFrameAt = 0;
          _smallTextPolicy.reset();
          _savedNoticeTimer?.cancel();
          setState(() {
            _zoneNoticeParcel = parcel;
            _placementLine = null;
            _confirmationParcel = parcel;
            // The package just saved is usually still under the camera.
            _labelLeftSinceSave = false;
            _lastFocusAt = -10000;
            _savedPostcode = parcel.postalCode;
          });
          final placementOf = widget.placementOf;
          if (placementOf != null) {
            unawaited(placementOf(parcel).then((line) {
              if (mounted && !_disposed && _zoneNoticeParcel?.id == parcel.id) {
                setState(() => _placementLine = line);
              }
            }).catchError((Object _) {}));
          }
          _savedNoticeTimer = Timer(const Duration(seconds: 2), () {
            if (mounted && !_disposed) {
              setState(() => _confirmationParcel = null);
            }
          });
        },
      );
      setState(() {
        _zones = zones;
        _assignmentReady = true;
        _assignmentLoadError = null;
      });
      if (!_editingAssignments && _finishedCount == null) {
        _queueCamera(_openCamera);
      }
    } catch (_) {
      if (mounted && !_disposed) {
        setState(() {
          _assignmentReady = false;
          _assignmentLoadError =
              'No se pudieron recuperar las zonas y paquetes guardados.';
        });
      }
    }
  }

  Future<void> _captureSettings(String action) async {
    if (_disposed ||
        _editingAssignments ||
        _assignments?.busy == true ||
        _assignments?.needsRetry == true) {
      return;
    }
    setState(() => _editingAssignments = true);
    _qualityGeneration++;
    _discardFrameSelection();
    _clearReading();
    _resetModels();
    _queueCamera(_releaseCamera);
    await _cameraQueue;
    if (!mounted || _disposed) return;
    try {
      if (action == 'zones') {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => CaptureZonesScreen(store: _assignmentStore),
          ),
        );
      } else if (action == 'places') {
        await _editPostalRoute();
      } else if (action == 'models') {
        await _editModels();
      } else if (action == 'parcels') {
        final load = await _assignmentStore.activeLoad();
        if (!mounted || _disposed) return;
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) =>
                CaptureParcelsScreen(store: _assignmentStore, loadId: load.id),
          ),
        );
      } else if (action == 'new_load') {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => RiderBizGradientAlertDialog(
            title: const Text('Empezar otra carga'),
            content: const Text(
              'El contador empezará en cero. Los paquetes de la carga anterior se conservarán.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Nueva carga'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await _assignmentStore.startNewLoad();
          _zoneNoticeParcel = null;
          _confirmationParcel = null;
        }
      }
      await _loadAssignments();
    } catch (_) {
      if (mounted && !_disposed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo completar el cambio. Los paquetes guardados se conservan.',
            ),
          ),
        );
      }
    } finally {
      if (mounted && !_disposed) {
        setState(() => _editingAssignments = false);
        if (_finishedCount == null) _queueCamera(_openCamera);
      }
    }
  }

  Widget _captureMenu({bool onCamera = false}) => RiderBizMoreMenu(
    color: onCamera ? Colors.white : null,
    icon: onCamera ? Icons.menu : Icons.more_vert,
    enabled: _assignmentReady && !_finishingLoad && _assignments?.busy != true && _assignments?.needsRetry != true,
    items: [
      PopupMenuItem<VoidCallback>(value: _finishReading,
        enabled: _reviewableSnapshot != null, child: const Text('Revisar lectura')),
      for (final action in const {
        'zones': 'Zonas de carga', 'parcels': 'Paquetes asignados',
        'places': 'Localidades habituales', 'new_load': 'Nueva carga',
      }.entries)
        PopupMenuItem<VoidCallback>(
          value: () => unawaited(_captureSettings(action.key)),
          child: Text(action.value)),
    ],
  );

  Future<void> _editPostalRoute() async {
    if (_editingPostalRoute || _editingModels || _disposed) {
      return;
    }
    setState(() => _editingPostalRoute = true);
    _qualityGeneration++;
    _discardFrameSelection();
    _clearReading();
    _resetModels();
    _smallTextPolicy.reset();
    try {
      final chosen = await Navigator.of(context).push<PostalRouteContext>(
        MaterialPageRoute(
          builder: (_) => PostalRouteEditor(
            catalog: _postalCatalog,
            persist: widget.onPostalRouteChanged,
            initial: _postalRoute,
          ),
        ),
      );
      if (!mounted || _disposed) {
        return;
      }
      if (chosen != null) {
        _session.updatePostalRoute(chosen);
        setState(() => _postalRoute = chosen);
      }
    } finally {
      if (mounted && !_disposed) {
        setState(() => _editingPostalRoute = false);
      }
    }
  }

  final _dhlGuideTracker = DhlConnectGuideTracker();
  final _dhlZoneTracker = DhlConnectGuideTracker();
  bool _dhlZonesLocked = false;
  LabelRegion? _dhlVisibleRegion;
  String _dhlZoneStatus = 'BUSCANDO RECUADRO';
  final _dhlTextTracker = DhlConnectGuideTracker();
  // Only the search rectangle survives a frame. Every package identifier is decoded again.
  ({Rect box, int width, int height, int rotation})? _matrixWindow;
  bool _confirmationBurstUsed = false;
  int _guidedReadCount = 0;
  LabelOcrFrame? _logoFrame;
  Future<VisualLogoScan>? _logoScan;

  void _resetModels() {
    _modelGeneration++;
    _dhlZonesLocked = false;
    _dhlVisibleRegion = null;
    _dhlZoneStatus = 'BUSCANDO RECUADRO';
    _dhlZoneTracker.reset();
    _guidedReadCount = 0;
    _modelTracker.reset();
    _dhlGuideTracker.reset();
    _dhlTextTracker.reset();
    _logoFrame = null;
    _logoScan = null;
    _generalNext = false;
  }

  Future<void> _editModels() async {
    if (_editingModels || _disposed || widget.onLabelModelsChanged == null) {
      return;
    }
    setState(() => _editingModels = true);
    _qualityGeneration++;
    _discardFrameSelection();
    _clearReading();
    _resetModels();
    final sample = _teachingSample;
    final copy = sample == null
        ? null
        : LogoLumaImage(
            Uint8List.fromList(sample.bytes),
            sample.width,
            sample.height,
          );
    try {
      await Navigator.of(context).push<List<LearnedLabelModel>>(
        MaterialPageRoute(
          builder: (_) => LabelModelsScreen(
            models: _models,
            sample: copy,
            persist: (next) async {
              await widget.onLabelModelsChanged!(next);
              if (mounted && !_disposed) {
                setState(() => _models = List.unmodifiable(next));
                _resetModels();
                _clearReading();
              }
            },
          ),
        ),
      );
    } finally {
      copy?.clear();
      if (mounted && !_disposed) setState(() => _editingModels = false);
    }
  }

  Future<TemplateOcrRead> _recognizeWithModels(
    MlKitLabelTextRecognizer recognizer,
    LabelOcrFrame frame,
  ) async {
    if (_guidedRecipientEnabled) {
      final view = _guidedView;
      if (view == null || frame.format != LabelFrameFormat.nv21) {
        return const TemplateOcrRead('', recipientBlock: true,
            operatorTextOnly: true);
      }
      final region = view.regionFor(width: frame.width, height: frame.height,
          frameRotation: frame.rotation);
      if (region == null) {
        if (_ocrDiagnostics) debugPrint('REAL_GUIDED_RECIPIENT status=waiting_for_matching_view');
        return const TemplateOcrRead('', recipientBlock: true,
            operatorTextOnly: true);
      }
      final generation = _modelGeneration;
      final epoch = _completionEpoch;
      final frameSeq = _ocrFrameSeq;
      final previous = _matrixWindow;
      _matrixWindow = null;
      AmazonMatrix? earlyMatrix;
      bool current() => !_disposed && _active && epoch == _completionEpoch && generation == _modelGeneration &&
          view.sameView(_guidedView);
      return GuidedRecipientReader.read(frame: frame, region: region,
        enhance: _smallTextVariants.takeNext(enabled: _enhanceLuma) ==
            OcrFrameVariant.localContrast,
        recognize: (crop) async {
          if (previous == null || previous.width != crop.width || previous.height != crop.height ||
              previous.rotation != crop.rotation) {
            return recognizer.recognizeDetailed(crop);
          }
          final window = previous.box.inflate(previous.box.longestSide * .32);
          final (address, marker) = await (recognizer.recognizeDetailed(crop),
              AmazonModel01.locateInRegion(crop, window)).wait;
          earlyMatrix = marker;
          return address;
        },
        recognizeContext: (crop) async {
          final cached = _contextCache;
          if (_contextReuse && _contextSettled && !_reusedLast && cached != null &&
              cached.width == crop.width && cached.height == crop.height && cached.rotation == crop.rotation) {
            _reusedLast = true;
            return cached.obs;
          }
          _reusedLast = false;
          final obs = await (_contextRecognizer ??= MlKitLabelTextRecognizer()).recognizeDetailed(crop);
          _contextCache = (obs: obs, width: crop.width, height: crop.height, rotation: crop.rotation);
          return obs;
        },
        matchAmazon: (crop, address, text) => AmazonModel01.readCamera(crop, address, text, recognizer.recognizeDetailed,
          earlyMatrix: earlyMatrix, diagnostic: _ocrDiagnostics ? debugPrint : null, onLocated: (box) {
            if (current()) _matrixWindow = (box: box, width: crop.width, height: crop.height, rotation: crop.rotation);
          }),
        isCurrent: current,
        // Test 02/12/2026: in dim light the carrier logos were missed in the
        // small context image and the rider had to pick the operator. While
        // a read address waits for its operator, the context image is taken
        // in more detail; this costs time only on those labels, which would
        // otherwise end in the operator question (3-5 s).
        contextLongSide: _detailLabel ? _contextDetailSide : guidedContextLongSide,
        // Seen in two frames: one stray logo hit of the previous label
        // (a CTT saw one on 02/12/2026) does not count.
        amazonSeenOnLabel: (_recentBrands(3000)['amazon'] ?? 0) >= 2,
        onMarks: _textTracking ? (marks) {
          if (current()) _showMarks([for (final m in marks) m.at(frameSeq)]);
        } : null,
        diagnostic: _ocrDiagnostics ? debugPrint : null);
    }
    final generation = _modelGeneration;
    if (frame.format != LabelFrameFormat.nv21) {
      return TemplateOcrRead(await recognizer.recognize(frame));
    }
    final image = LogoLumaImage.fromNv21(
      frame.bytes,
      width: frame.width,
      height: frame.height,
      rowStride: frame.bytesPerRow,
      rotation: frame.rotation,
    );
    _teachingSample?.clear();
    _teachingSample = LogoLumaImage(
      Uint8List.fromList(image.bytes),
      image.width,
      image.height,
    );
    LabelModelMatch? match;
    LabelRegion? dhlRegion, geometry;
    var visual = const VisualLogoScan(performed: false);
    try {
      final results = await Future.wait<Object>([
        LabelModelEngine.matchOffThread(
          image,
          _models,
        ).then<Object>((value) => (value,)),
        // Geometry is not carrier evidence. A current logo or current text
        // must authorize the crop before these bounds can be used.
        DhlConnectAddressGuide.locateOffThread(
          image,
          dhlVisible: true,
        ).then<Object>((value) => (value,)),
        _visualOperators
            ? _detectOperatorLogos(
                frame,
              ).catchError((Object _) => const VisualLogoScan(performed: false))
            : Future.value(const VisualLogoScan(performed: false)),
      ]);
      match = (results[0] as (LabelModelMatch?,)).$1;
      geometry = (results[1] as (LabelRegion?,)).$1;
      visual = results[2] as VisualLogoScan;
      _dhlVisibleRegion = geometry;
      if (DhlConnectAddressGuide.eligible(visual)) {
        dhlRegion = geometry;
      }
    } catch (_) {
      if (generation != _modelGeneration || _disposed) rethrow;
      _modelTracker.reset();
      _dhlGuideTracker.reset();
      _dhlTextTracker.reset();
    } finally {
      image.clear();
    }
    if (generation != _modelGeneration || _disposed) {
      throw StateError('Template scope changed.');
    }
    // Once the corner layout is visible, OCR only its operator header and
    // recipient interior. A missing corner after authorization means wait;
    // it must never cause a full-sheet fallback for this label.
    if (DhlConnectAddressGuide.eligible(visual)) {
      _dhlZonesLocked = true;
    }
    if (geometry != null || _dhlZonesLocked) {
      final stableRecipient = _dhlZoneTracker.take(
        geometry,
        _frameClock.elapsedMilliseconds,
        periodicGeneral: false,
      );
      _dhlZoneStatus = geometry == null
          ? 'BUSCANDO RECUADRO'
          : stableRecipient == null
          ? 'ESTABILIZANDO RECUADRO'
          : 'IDENTIFICANDO OPERADOR';
      final zones = await DhlConnectZoneReader.read(
        geometry: geometry,
        stableRecipient: stableRecipient,
        visual: visual,
        recognizeRegion: (region) =>
            _recognizeZoneObservation(recognizer, frame, region, generation),
      );
      if (generation != _modelGeneration || _disposed) {
        throw StateError('Template scope changed.');
      }
      if (zones.authorized) _dhlZonesLocked = true;
      final observation = zones.address;
      if (observation != null) _dhlZoneStatus = 'LEYENDO RECUADRO';
      if (_ocrDiagnostics) {
        debugPrint(
          'REAL_DHL_ZONES corners=${geometry != null} authorized=${zones.authorized} '
          'recipient_read=${observation != null} full_frame_ocr=false',
        );
      }
      return TemplateOcrRead(
        observation?.text ?? '',
        parsingText: observation == null
            ? null
            : DhlConnectSpatialBlock.clean(observation, recipientBlock: true),
        recipientBlock: true,
        modelName: zones.authorized ? DhlConnectAddressGuide.name : null,
        brandId: zones.authorized ? 'dhl' : null,
        operatorText: zones.operatorText,
      );
    }
    if (_session.latest?.operatorEvidence.conflict == true) {
      _generalNext = true;
      _modelTracker.reset();
      _dhlGuideTracker.reset();
      _dhlTextTracker.reset();
    }
    final guided = _modelTracker.take(match, _frameClock.elapsedMilliseconds);
    final dhlGuided = _dhlGuideTracker.take(
      dhlRegion,
      _frameClock.elapsedMilliseconds,
    );
    final cropRegion =
        guided?.model.delivery.inside(guided.bounds) ?? dhlGuided;
    final modelName = guided?.model.name ?? DhlConnectAddressGuide.name;
    final brandId = guided?.model.brandId ?? 'dhl';
    final general = _generalNext || _guidedReadCount >= 3;
    _generalNext = false;
    if (cropRegion == null || general) {
      _guidedReadCount = 0;
      final observation = _smallText
          ? await _recognizeSmallTextDetailed(recognizer, frame)
          : await recognizer.recognizeDetailed(frame);
      final text = observation.text;
      final parsingText = DhlConnectSpatialBlock.clean(observation);
      if (generation != _modelGeneration || _disposed) {
        throw StateError('Template scope changed.');
      }
      final ordinary = RealLabelProbeParser.parse(
        parsingText,
        postalCatalog: _postalCatalog,
        countryCode: _postalRoute.countryCode,
        routePlaceIds: _postalRoute.placeIds,
      );
      final needsRecovery =
          !ordinary.hasAddress ||
          ordinary.fields['DESTINATARIO_CANDIDATO'] == null;
      final recovery = _dhlTextTracker.take(
        needsRecovery && DhlConnectAddressGuide.eligibleText(text, visual)
            ? geometry
            : null,
        _frameClock.elapsedMilliseconds,
      );
      if (recovery == null) {
        return TemplateOcrRead(text, parsingText: parsingText);
      }
      return _recognizeGuidedRegion(
        recognizer,
        frame,
        recovery,
        generation: generation,
        modelName: DhlConnectAddressGuide.name,
        brandId: 'dhl',
        recipientBlock: true,
        modelSource: 'dhl_text_corners',
        operatorText: 'DHL',
        fallbackText: text,
      );
    }
    _dhlTextTracker.reset();
    _guidedReadCount++;
    return _recognizeGuidedRegion(
      recognizer,
      frame,
      cropRegion,
      generation: generation,
      modelName: modelName,
      brandId: brandId,
      recipientBlock: guided == null,
      modelSource: guided == null ? 'dhl_corners' : 'learned',
    );
  }

  Future<OcrTextObservation> _recognizeZoneObservation(
    MlKitLabelTextRecognizer recognizer,
    LabelOcrFrame frame,
    LabelRegion region,
    int generation,
  ) async {
    final input = await TemplateNv21Input.prepareOffThread(
      frame.bytes,
      width: frame.width,
      height: frame.height,
      rotation: frame.rotation,
      region: region,
      enhance: _enhanceLuma,
    );
    try {
      if (generation != _modelGeneration || _disposed) {
        throw StateError('Template scope changed.');
      }
      return await recognizer.recognizeDetailed(
        LabelOcrFrame(
          bytes: input.bytes,
          width: input.width,
          height: input.height,
          bytesPerRow: input.width,
          rotation: input.rotation,
          format: LabelFrameFormat.nv21,
        ),
      );
    } finally {
      input.clear();
    }
  }

  Future<TemplateOcrRead> _recognizeGuidedRegion(
    MlKitLabelTextRecognizer recognizer,
    LabelOcrFrame frame,
    LabelRegion cropRegion, {
    required int generation,
    required String modelName,
    required String brandId,
    required bool recipientBlock,
    required String modelSource,
    String operatorText = '',
    String? fallbackText,
  }) async {
    TemplateNv21Input? input;
    try {
      input = await TemplateNv21Input.prepareOffThread(
        frame.bytes,
        width: frame.width,
        height: frame.height,
        rotation: frame.rotation,
        region: cropRegion,
        enhance: _enhanceLuma,
      );
      if (generation != _modelGeneration || _disposed) {
        throw StateError('Template scope changed.');
      }
    } catch (_) {
      input?.clear();
      if (generation != _modelGeneration || _disposed) rethrow;
      _modelTracker.reset();
      _dhlGuideTracker.reset();
      _dhlTextTracker.reset();
      if (fallbackText != null) return TemplateOcrRead(fallbackText);
      return TemplateOcrRead(
        _smallText
            ? await _recognizeSmallText(recognizer, frame)
            : await recognizer.recognize(frame),
      );
    }
    try {
      final observation = await recognizer.recognizeDetailed(
        LabelOcrFrame(
          bytes: input.bytes,
          width: input.width,
          height: input.height,
          bytesPerRow: input.width,
          rotation: input.rotation,
          format: LabelFrameFormat.nv21,
        ),
      );
      final text = observation.text;
      final parsingText = DhlConnectSpatialBlock.clean(
        observation,
        recipientBlock: recipientBlock,
      );
      final draft = RealLabelProbeParser.parse(
        parsingText,
        recipientBlock: recipientBlock,
        postalCatalog: _postalCatalog,
        countryCode: _postalRoute.countryCode,
        routePlaceIds: _postalRoute.placeIds,
      );
      if (!draft.hasAddress) {
        _generalNext = true;
        _modelTracker.reset();
        _dhlGuideTracker.reset();
        _dhlTextTracker.reset();
      }
      if (_ocrDiagnostics) {
        debugPrint(
          'REAL_LABEL_MODEL applied=true source=$modelSource crop_width=${input.width} crop_height=${input.height} next_general=$_generalNext',
        );
      }
      return TemplateOcrRead(
        text,
        modelName: modelName,
        brandId: brandId,
        recipientBlock: recipientBlock,
        operatorText: operatorText,
        parsingText: parsingText,
      );
    } catch (_) {
      _generalNext = true;
      _modelTracker.reset();
      _dhlGuideTracker.reset();
      _dhlTextTracker.reset();
      if (generation != _modelGeneration || _disposed) rethrow;
      if (fallbackText != null) return TemplateOcrRead(fallbackText);
      rethrow;
    } finally {
      input.clear();
    }
  }

  void _queueCamera(Future<void> Function() action) {
    _cameraQueue = _cameraQueue.then((_) async {
      try {
        await action();
      } catch (_) {
        await _releaseCamera();
        _setCameraError(
          'No se pudo abrir la cámara. Revisa el permiso y reintenta.',
        );
      }
    });
  }

  Future<VisualLogoScan> _detectOperatorLogos(LabelOcrFrame frame) {
    if (identical(_logoFrame, frame) && _logoScan != null) return _logoScan!;
    _logoFrame = frame;
    return _logoScan = _scanOperatorLogos(frame);
  }

  Future<VisualLogoScan> _scanOperatorLogos(LabelOcrFrame frame) async {
    if (frame.format != LabelFrameFormat.nv21) {
      return const VisualLogoScan(performed: false);
    }
    final thumbnail = LogoLumaImage.fromNv21(
      frame.bytes,
      width: frame.width,
      height: frame.height,
      rowStride: frame.bytesPerRow,
      rotation: frame.rotation,
    );
    try {
      return await VisualLogoDetector.detectOffThread(thumbnail);
    } finally {
      thumbnail.clear();
    }
  }

  Future<String> _recognizeSmallText(
    MlKitLabelTextRecognizer recognizer,
    LabelOcrFrame frame,
  ) async => (await _recognizeSmallTextDetailed(recognizer, frame)).text;

  Future<OcrTextObservation> _recognizeSmallTextDetailed(
    MlKitLabelTextRecognizer recognizer,
    LabelOcrFrame frame,
  ) async {
    final view = _smallTextPolicy.take(
      previousDraft: _session.latest?.draft,
      nowMilliseconds: _frameClock.elapsedMilliseconds,
    );
    final enhanced =
        _smallTextVariants.takeNext(enabled: _enhanceLuma) ==
        OcrFrameVariant.localContrast;
    final clock = Stopwatch()..start();
    OcrSmallTextInput? prepared;
    try {
      try {
        prepared = await OcrSmallTextInput.prepareOffThread(
          frame.bytes,
          width: frame.width,
          height: frame.height,
          rowStride: frame.bytesPerRow,
          rotation: frame.rotation,
          view: view,
          enhance: enhanced,
        );
      } catch (_) {
        // Preserve the native read if preprocessing is unavailable.
      }
      final input = prepared == null
          ? frame
          : LabelOcrFrame(
              bytes: prepared.bytes,
              width: prepared.width,
              height: prepared.height,
              bytesPerRow: prepared.width,
              rotation: prepared.rotation,
              format: frame.format,
            );
      final preparationMs = clock.elapsedMilliseconds;
      if (_ocrDiagnostics) {
        debugPrint(
          'REAL_SMALL_TEXT_INPUT view=${view.name} '
          'fallback=${prepared == null} width=${input.width} height=${input.height} '
          'rotation=${input.rotation} enhanced=${prepared != null && enhanced} '
          'prepare_ms=$preparationMs',
        );
      }
      final nativeClock = Stopwatch()..start();
      try {
        return await recognizer.recognizeDetailed(input);
      } finally {
        if (_ocrDiagnostics) {
          debugPrint(
            'REAL_SMALL_TEXT_TIMING view=${view.name} '
            'prepare_ms=$preparationMs native_ms=${nativeClock.elapsedMilliseconds} '
            'total_ms=${clock.elapsedMilliseconds}',
          );
        }
      }
    } finally {
      prepared?.clear();
    }
  }

  String _operatorSummary(RealLabelProbeSnapshot? snapshot) {
    final evidence = snapshot?.operatorEvidence;
    if (evidence == null || !evidence.isKnown) {
      return evidence?.conflict == true
          ? 'Operador / marca: señales diferentes · revisa'
          : 'Operador / marca: sin identificar';
    }
    final source = switch (evidence.source) {
      OperatorEvidenceSource.text => 'texto',
      OperatorEvidenceSource.logo => 'logo',
      OperatorEvidenceSource.both => 'texto y logo',
      OperatorEvidenceSource.template => 'diseño enseñado',
      OperatorEvidenceSource.combined => 'diseño y otras señales',
      OperatorEvidenceSource.selected => 'operador elegido',
      _ => 'pendiente',
    };
    final status = snapshot!.operatorRepeated
        ? 'repetido en dos capturas'
        : 'candidato';
    return '${evidence.label!} · $source · $status';
  }

  void _setCameraError(String? message) {
    if (!mounted || _disposed || _cameraError == message) {
      return;
    }
    setState(() => _cameraError = message);
  }

  Future<void> _openCamera() async {
    if (!_active ||
        _disposed ||
        _finishedCount != null ||
        !_assignmentReady ||
        !_zones.any((z) => z.placeKeys.isNotEmpty) ||
        _editingAssignments) {
      return;
    }
    final cameras = await availableCameras();
    if (!_active ||
        _disposed ||
        _finishedCount != null ||
        !_assignmentReady ||
        !_zones.any((z) => z.placeKeys.isNotEmpty) ||
        _editingAssignments) {
      return;
    }
    final backCameras = cameras.where(
      (camera) => camera.lensDirection == CameraLensDirection.back,
    );
    if (backCameras.isEmpty) {
      throw StateError('A rear camera is required.');
    }
    final camera = CameraController(
      backCameras.first,
      _highDetail ? ResolutionPreset.veryHigh : ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.nv21,
    );
    _qualityGeneration++;
    _qualitySchedule.reset();
    _inputSchedule.reset();
    _lightMode = widget.initialLightMode ?? OcrLightMode.auto;
    _lightPolicy.reset();
    _autoLightDesired = false;
    _torchOn = false;
    _lightUnavailable = false;
    _lightTarget = null;
    _camera = camera;
    await camera.initialize();
    if (!_active ||
        _disposed ||
        _finishedCount != null ||
        !_assignmentReady ||
        !_zones.any((z) => z.placeKeys.isNotEmpty) ||
        _editingAssignments) {
      await _releaseCamera();
      return;
    }
    _configuringLabelCamera = true;
    _frameMetricsWritten = false;
    try {
      await camera.startImageStream(_onFrame);
      await _configureLabelCamera(camera);
      _requestDesiredLight(camera);
    } finally {
      _configuringLabelCamera = false;
    }
    if (!_active ||
        _disposed ||
        _finishedCount != null ||
        !_assignmentReady ||
        !_zones.any((z) => z.placeKeys.isNotEmpty) ||
        _editingAssignments) {
      await _releaseCamera();
      return;
    }
    if (mounted && !_disposed) {
      setState(() => _cameraError = null);
    }
  }

  Future<void> _configureLabelCamera(CameraController camera) async {
    Future<bool> attempt(Future<void> Function() action) async {
      if (_disposed ||
          !_active ||
          _finishedCount != null ||
          !identical(_camera, camera) ||
          !camera.value.isInitialized) {
        return false;
      }
      try {
        await action();
        return true;
      } on CameraException {
        return false;
      }
    }

    final focusAuto = await attempt(() => camera.setFocusMode(FocusMode.auto));
    final focusPointSupported = camera.value.focusPointSupported;
    final focusCenter =
        focusPointSupported &&
        await attempt(() => camera.setFocusPoint(const Offset(0.5, 0.5)));
    final exposureAuto = await attempt(
      () => camera.setExposureMode(ExposureMode.auto),
    );
    final exposurePointSupported = camera.value.exposurePointSupported;
    final exposureCenter =
        exposurePointSupported &&
        await attempt(() => camera.setExposurePoint(const Offset(0.5, 0.5)));
    if (_ocrDiagnostics) {
      debugPrint(
        'REAL_OCR_CAMERA focus_supported=$focusPointSupported '
        'focus_auto_set=$focusAuto focus_center_set=$focusCenter '
        'exposure_auto_set=$exposureAuto exposure_center_set=$exposureCenter',
      );
    }
  }

  Future<void> _releaseCamera() async {
    _qualityGeneration++;
    _qualitySchedule.reset();
    _inputSchedule.reset();
    _lightPolicy.reset();
    _discardFrameSelection();
    final camera = _camera;
    _camera = null;
    if (camera != null) {
      try {
        await _lightQueue;
        if (_autoLight && camera.value.isInitialized) {
          try {
            await camera.setFlashMode(FlashMode.off);
          } catch (_) {
            // Unsupported torch must not prevent camera disposal.
          }
        }
        await camera.dispose();
      } catch (_) {
        // No raw native error output.
      }
    }
    if (mounted && !_disposed) {
      setState(() {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active == _active) {
      return;
    }
    _active = active;
    // Back from the operator's app: the time spent outside counts (wall
    // clock), so the container question shows at once if it is due.
    if (active) {
      scheduleMicrotask(_checkContainerIdle);
      unawaited(_ambientLight.start());
    }
    _qualityGeneration++;
    _discardFrameSelection();
    _smallTextPolicy.reset();
    _smallTextVariants.reset();
    _clearReading();
    _resetModels();
    _queueCamera(() async {
      await _releaseCamera();
      if (active && _active && !_disposed) {
        await _openCamera();
      }
    });
    if (mounted) {
      setState(() {});
    }
  }

  void _discardFrameSelection() {
    _frameSelectionTimer?.cancel();
    _frameSelectionTimer = null;
    _frameSelection.clear();
  }

  void _submitSelectedFrame(CameraController camera) {
    _frameSelectionTimer = null;
    final frame = _frameSelection.takeBest();
    if (frame == null) {
      return;
    }
    if (!_active ||
        _disposed ||
        _mismatchDialogOpen ||
        _completing ||
        _editingAssignments ||
        _assignments?.busy == true ||
        _assignments?.needsRetry == true ||
        _editingPostalRoute ||
        _editingModels ||
        _finishedCount != null ||
        _configuringLabelCamera ||
        !identical(_camera, camera) ||
        _session.isBusy) {
      frame.clear();
      return;
    }
    unawaited(_session.recognize(frame));
  }

  void _recordCaptureFrameDiagnostic(
    CameraImage image,
    CameraController camera,
    int rotation,
  ) {
    if (!_ocrDiagnostics || _frameMetricsWritten) {
      return;
    }
    _frameMetricsWritten = true;
    const temporalFields = bool.fromEnvironment('OCR_TEMPORAL_FIELDS');
    const visibleFixtureGate =
        bool.fromEnvironment('ENABLE_SYNTHETIC_OCR') &&
        bool.fromEnvironment('OCR_VISIBLE_FIXTURE_GATE');
    debugPrint(
      'REAL_OCR_OPTIONS temporal_fields=$temporalFields '
      'fast_capture=$_fastCapture '
      'direct_interval_ms=${_capturePacing.minimumIntervalMilliseconds} '
      'visible_fixture_gate=$visibleFixtureGate '
      'luma_enhancement=$_enhanceLuma direct_frames=$_directFrames '
      'auto_light=$_autoLight fast_input=$_fastInput',
    );
    final plane = image.planes.single;
    debugPrint(
      'REAL_OCR_FRAME width=${image.width} height=${image.height} '
      'planes=${image.planes.length} '
      'nv21=${image.format.group == ImageFormatGroup.nv21} '
      'row_stride=${plane.bytesPerRow} bytes=${plane.bytes.length} '
      'sensor_rotation=${camera.description.sensorOrientation} '
      'device_orientation=${camera.value.deviceOrientation.index} '
      'input_rotation=$rotation direct=$_directFrames',
    );
  }

  bool _canUseCamera(CameraController camera, int generation) =>
      !_disposed &&
      _active &&
      _finishedCount == null &&
      !_mismatchDialogOpen && !_completing &&
      generation == _qualityGeneration &&
      identical(_camera, camera) &&
      camera.value.isInitialized;

  void _requestDesiredLight(CameraController camera) {
    if (!_autoLight || _lightUnavailable) {
      return;
    }
    final desired = switch (_lightMode) {
      OcrLightMode.auto => _autoLightDesired,
      OcrLightMode.on => true,
      OcrLightMode.off => false,
    };
    if (_lightTarget == desired) {
      return;
    }
    _lightTarget = desired;
    final generation = _qualityGeneration;
    _lightQueue = _lightQueue.then((_) async {
      if (!_canUseCamera(camera, generation)) {
        return;
      }
      final latest = switch (_lightMode) {
        OcrLightMode.auto => _autoLightDesired,
        OcrLightMode.on => true,
        OcrLightMode.off => false,
      };
      try {
        await camera.setFlashMode(latest ? FlashMode.torch : FlashMode.off);
        if (!_canUseCamera(camera, generation)) {
          return;
        }
        if (mounted) {
          setState(() => _torchOn = latest);
        }
        if (_ocrDiagnostics) {
          debugPrint(
            'REAL_OCR_LIGHT supported=true on=$latest mode=${_lightMode.name}',
          );
        }
      } catch (_) {
        if (!_canUseCamera(camera, generation)) {
          return;
        }
        if (mounted) {
          setState(() => _lightUnavailable = true);
        }
        if (_ocrDiagnostics) {
          debugPrint('REAL_OCR_LIGHT supported=false');
        }
      }
    });
  }

  void _changeLightMode(OcrLightMode mode) {
    setState(() {
      _lightMode = mode;
      _lightUnavailable = false;
    });
    _lightPolicy.reset();
    _autoLightDesired = false;
    _lightTarget = null;
    final camera = _camera;
    if (camera != null) {
      _requestDesiredLight(camera);
    }
  }

  void _observeIllumination(CameraImage image, CameraController camera) {
    final policyOn = _autoLight && _lightMode == OcrLightMode.auto && !_lightUnavailable;
    if (!policyOn && !_lightDebug) {
      return;
    }
    try {
      final plane = image.planes.single;
      final sample = OcrLumaProcessor.sample(
        plane.bytes,
        width: image.width,
        height: image.height,
        rowStride: plane.bytesPerRow,
      );
      if (_lightDebug && _frameClock.elapsedMilliseconds - _lightDebugAt > 500 && mounted) {
        _lightDebugAt = _frameClock.elapsedMilliseconds;
        setState(() => _lastLuma70 = sample.percentile70);
        if (_ocrDiagnostics) {
          debugPrint('REAL_LIGHT_SAMPLE lux=${_ambientLight.lux?.round()} luma70=${sample.percentile70} torch=$_torchOn');
        }
      }
      if (!policyOn) return;
      final desired = _lightPolicy.observe(
        luma70: sample.percentile70,
        nowMilliseconds: _frameClock.elapsedMilliseconds,
        lux: _useAmbientLight ? _ambientLight.lux : null,
      );
      if (desired && !_autoLightDesired && _ocrDiagnostics) {
        debugPrint('REAL_OCR_LIGHT auto_on=true lux=${_ambientLight.lux?.round()} luma70=${sample.percentile70}');
      }
      if (desired != _autoLightDesired) {
        _autoLightDesired = desired;
        _requestDesiredLight(camera);
      }
    } on ArgumentError {
      // Unsupported sampling geometry never interrupts recognition.
    }
  }

  Future<void> _submitQualityFrame(
    CameraController camera,
    LabelOcrFrame original,
  ) async {
    if (_preparingFrame) {
      original.clear();
      return;
    }
    _preparingFrame = true;
    final generation = _qualityGeneration;
    LabelOcrFrame? processed;
    final clock = Stopwatch()..start();
    var variant = 'original';
    final detail = _inputSchedule.takeDetail(enabled: _fastInput);
    final enhance =
        _qualitySchedule.takeNext(enabled: _enhanceLuma && !_smallText) ==
        OcrFrameVariant.localContrast;
    try {
      if (!_smallText &&
          _fastInput &&
          (enhance ||
              (!detail &&
                  (original.width > OcrFastInput.fastLongEdge ||
                      original.height > OcrFastInput.fastLongEdge)))) {
        try {
          final input = await OcrFastInput.prepareOffThread(
            original.bytes,
            width: original.width,
            height: original.height,
            rowStride: original.bytesPerRow,
            detail: detail,
            enhance: enhance,
          );
          processed = LabelOcrFrame(
            bytes: input.bytes,
            width: input.width,
            height: input.height,
            bytesPerRow: input.width,
            rotation: original.rotation,
            format: original.format,
          );
          variant = enhance ? 'local_contrast' : 'original';
        } catch (_) {
          variant = 'fallback_original';
        }
      } else if (!_smallText && !_fastInput && enhance) {
        try {
          final bytes = await OcrLumaProcessor.enhanceOffThread(
            original.bytes,
            width: original.width,
            height: original.height,
            rowStride: original.bytesPerRow,
          );
          processed = LabelOcrFrame(
            bytes: bytes,
            width: original.width,
            height: original.height,
            bytesPerRow: original.bytesPerRow,
            rotation: original.rotation,
            format: original.format,
          );
          variant = 'local_contrast';
        } catch (_) {
          variant = 'fallback_original';
        }
      }
      _qualitySamples++;
      if (_ocrDiagnostics) {
        final elapsed = clock.elapsedMilliseconds;
        debugPrint(
          'REAL_OCR_PREPROCESS sample=$_qualitySamples variant=$variant elapsed_ms=$elapsed',
        );
        if (_ocrDiagnostics) {
          final input = processed ?? original;
          debugPrint(
            '${_smallText ? 'REAL_OCR_CAPTURE_INPUT' : 'REAL_OCR_INPUT'} sample=$_qualitySamples '
            'at_ms=${_frameClock.elapsedMilliseconds} '
            'width=${input.width} height=${input.height} '
            'detail=$detail rotation=${input.rotation}',
          );
        }
      }
      if (_canUseCamera(camera, generation) && !_session.isBusy) {
        final beforeCount = _session.confirmedSnapshots;
        await _session.recognize(processed ?? original);
        if (_ocrDiagnostics && _canUseCamera(camera, generation)) {
          debugPrint(
            'REAL_OCR_PIPELINE sample=$_qualitySamples '
            'at_ms=${_frameClock.elapsedMilliseconds} '
            'elapsed_ms=${clock.elapsedMilliseconds} '
            'confirmation_delta=${_session.confirmedSnapshots - beforeCount}',
          );
        }
      }
    } finally {
      processed?.clear();
      original.clear();
      _preparingFrame = false;
    }
  }

  void _onFrame(CameraImage image) {
    final camera = _camera;
    if (_textTracking && _guidedRecipientEnabled && camera != null && _active && !_disposed) {
      _trackMotion(image, camera);
    }
    if (!_active ||
        _disposed ||
        _mismatchDialogOpen ||
        _completing ||
        _editingAssignments ||
        _assignments?.busy == true ||
        _assignments?.needsRetry == true ||
        _editingPostalRoute ||
        _editingModels ||
        _finishedCount != null ||
        _configuringLabelCamera ||
        camera == null ||
        _preparingFrame ||
        _session.isBusy) {
      _discardFrameSelection();
      return;
    }
    final elapsed = _frameClock.elapsedMilliseconds;
    final collecting = _frameSelectionTimer?.isActive ?? false;
    if (!collecting && elapsed < _nextFrameAt) {
      return;
    }
    if (image.format.group != ImageFormatGroup.nv21 ||
        image.planes.length != 1) {
      _discardFrameSelection();
      _setCameraError('Formato de cámara no compatible con esta prueba.');
      return;
    }
    _observeIllumination(image, camera);
    if (_cameraError != null) {
      _setCameraError(null);
    }
    final orientation = switch (camera.value.deviceOrientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    final rotation =
        (camera.description.sensorOrientation - orientation + 360) % 360;
    _recordCaptureFrameDiagnostic(image, camera, rotation);
    if (_directFrames) {
      _ocrFrameSeq = _motion.sequence;
      _nextFrameAt = _capturePacing.nextSubmissionAt(elapsed);
      _discardFrameSelection();
      final plane = image.planes.single;
      unawaited(
        _submitQualityFrame(
          camera,
          LabelOcrFrame(
            bytes: Uint8List.fromList(plane.bytes),
            width: image.width,
            height: image.height,
            bytesPerRow: plane.bytesPerRow,
            rotation: rotation,
            format: LabelFrameFormat.nv21,
          ),
        ),
      );
      return;
    }
    if (!_frameSelection.matchesGeometry(
      width: image.width,
      height: image.height,
      rotation: rotation,
    )) {
      _discardFrameSelection();
    }
    if (!_frameSelection.canAcceptFrame) {
      return;
    }
    final plane = image.planes.single;
    _frameSelection.offer(
      LabelOcrFrame(
        bytes: Uint8List.fromList(plane.bytes),
        width: image.width,
        height: image.height,
        bytesPerRow: plane.bytesPerRow,
        rotation: rotation,
        format: LabelFrameFormat.nv21,
      ),
    );
    if (_frameSelectionTimer == null) {
      _nextFrameAt = elapsed + 350;
      _frameSelectionTimer = Timer(
        const Duration(milliseconds: 120),
        () => _submitSelectedFrame(camera),
      );
    }
  }

  @override
  void dispose() {
    _qualityGeneration++;
    _disposed = true;
    _active = false;
    WidgetsBinding.instance.removeObserver(this);
    _discardFrameSelection();
    _teachingSample?.clear();
    _resetModels();
    _session.dispose();
    _savedNoticeTimer?.cancel();
    _containerTimer?.cancel();
    _textMarksTimer?.cancel();
    _motionFrame.dispose();
    unawaited(_ambientLight.stop());
    _assignments?.dispose();
    if (widget.assignmentStore == null) {
      unawaited(
        (_assignments?.work ?? Future<void>.value()).whenComplete(
          _assignmentStore.database.close,
        ),
      );
    }
    _queueCamera(_releaseCamera);
    super.dispose();
  }

  Widget _buildCameraPreview(CameraController camera) {
    return ValueListenableBuilder<CameraValue>(
      valueListenable: camera,
      builder: (context, value, _) {
        if (!value.isInitialized) {
          return const ColoredBox(color: Colors.black);
        }
        final orientation = value.isRecordingVideo
            ? value.recordingOrientation!
            : (value.previewPauseOrientation ??
                  value.lockedCaptureOrientation ??
                  value.deviceOrientation);
        final landscape =
            orientation == DeviceOrientation.landscapeLeft ||
            orientation == DeviceOrientation.landscapeRight;
        final aspect = landscape ? value.aspectRatio : 1 / value.aspectRatio;
        final deviceDegrees = switch (orientation) {
          DeviceOrientation.portraitUp => 0,
          DeviceOrientation.landscapeLeft => 90,
          DeviceOrientation.portraitDown => 180,
          DeviceOrientation.landscapeRight => 270,
        };
        final previewRotation = (camera.description.sensorOrientation - deviceDegrees + 360) % 360;
        return LayoutBuilder(builder: (context, bounds) {
          final guide = GuidedRecipientGeometry(bounds.biggest, aspect, previewRotation);
          if (_guidedRecipientEnabled) _guidedView = guide;
          return Stack(fit: StackFit.expand, children: [GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: (details) => unawaited(_refocus(Offset(
              (details.localPosition.dx / bounds.maxWidth).clamp(0.0, 1.0),
              (details.localPosition.dy / bounds.maxHeight).clamp(0.0, 1.0)), 'tap')),
          child: CoverCameraPreview(
          aspectRatio: aspect,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CameraPreview(camera),
              // Outlines over the label's own text, in the camera's space so
              // display cropping cannot shift them. Never a fill: the text
              // and the reading box stay visible.
              if (_textTracking && _textMarks.isNotEmpty && !_mismatchDialogOpen)
                IgnorePointer(child: CustomPaint(painter: TextTrackingPainter(_textMarks,
                    streetInDoubt: _session.latest?.streetNotFound == true,
                    shiftSince: _motion.shiftSince, repaint: _motionFrame))),
              if (!_mismatchDialogOpen && !_guidedRecipientEnabled && _dhlVisibleRegion != null)
                IgnorePointer(
                  child: CustomPaint(
                    painter: _DhlRecipientRegionPainter(_dhlVisibleRegion!),
                  ),
                ),
            ],
          ),
        )),
          if (_guidedRecipientEnabled && guide.valid && !_mismatchDialogOpen)
            // The 2D-code hint only while an Amazon label is under the camera,
            // never because Amazon is the chosen operator: on other labels it
            // would send the rider looking for a code that is not there.
            GuidedRecipientOverlay(geometry: guide, amazonSelected:
              _session.latest?.operatorEvidence.brand?.id == 'amazon'),
          // «Leído» under the reading box, never over it, until the next
          // confirmed reading (Danny, 24/11/2026).
          if (_lightDebug && guide.valid)
            Positioned(
              top: guide.frame.top - 34,
              left: guide.frame.left,
              child: IgnorePointer(child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: .7),
                    borderRadius: BorderRadius.circular(8)),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text('Luz ${_ambientLight.lux?.round() ?? '—'} lux · imagen ${_lastLuma70 ?? '—'} · flash ${_torchOn ? 'sí' : 'no'}',
                      key: const ValueKey('light-debug'),
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700))),
              )),
            ),
          if (_textTracking && _guidedRecipientEnabled && guide.valid && !_mismatchDialogOpen)
            Positioned(
              top: guide.frame.top - (_lightDebug ? 66 : 34),
              right: bounds.maxWidth - guide.frame.right,
              child: ReadingDots(
                address: (_session.latest?.draft.fields['DIRECCION'] ?? '').trim().isNotEmpty,
                postcode: (_session.latest?.draft.fields['CP'] ?? '').trim().isNotEmpty,
                operator: _session.latest?.operatorEvidence.brand != null,
              ),
            ),
          if (_containerPrompt && !_mismatchDialogOpen && guide.valid)
            Positioned(
              top: guide.frame.bottom + 12,
              left: guide.frame.left,
              right: bounds.maxWidth - guide.frame.right,
              child: ContainerChangePanel(
                current: widget.selectedOperator?.call() ?? '',
                others: ContainerChangePanel.ordered(widget.operators, widget.selectedOperatorId, _operatorUses),
                onKeep: _keepContainer,
                onSelect: (id) => unawaited(_changeContainer(id)),
              ),
            )
          else if (_zoneNoticeParcel != null && !_mismatchDialogOpen && guide.valid)
            Positioned(
              top: guide.frame.bottom + 12,
              left: guide.frame.left,
              right: bounds.maxWidth - guide.frame.right,
              child: SavedReadingStrip(
                operatorLabel: _zoneNoticeParcel!.visibleBrandName,
                street: _zoneNoticeParcel!.street,
                zoneName: _zoneNoticeParcel!.zoneName,
                placement: _placementLine,
                trailing: widget.readingTrailing?.call(_zoneNoticeParcel!),
              ),
            ),
        ]);
        });
      },
    );
  }

  RealLabelProbeSnapshot? get _reviewableSnapshot {
    final current = _session.latest;
    final saved = _assignments?.lastSnapshot;
    if (current != null &&
        current.draft.rawText.trim().isNotEmpty &&
        (saved == null ||
            current.draft.addressKey != saved.draft.addressKey ||
            _assignments?.operatorIssue(current) != null ||
            _assignments?.error != null)) {
      return current;
    }
    return saved ?? current;
  }

  bool _finishingLoad = false;
  Future<void> _finishLoad() async {
    if (_finishingLoad ||
        _assignments?.busy == true ||
        _assignments?.needsRetry == true) {
      return;
    }
    setState(() => _finishingLoad = true);
    try {
      _active = false;
      _qualityGeneration++;
      _discardFrameSelection();
      _queueCamera(_releaseCamera);
      await _cameraQueue;
      await widget.onLoadFinished?.call();
    } catch (_) {
      if (mounted && !_disposed) {
        _active = true;
        _setCameraError(
          'No se pudo terminar la carga. Tus paquetes siguen guardados; reintenta.',
        );
        _queueCamera(_openCamera);
      }
    } finally {
      if (mounted && !_disposed) setState(() => _finishingLoad = false);
    }
  }

  void _finishReading() {
    final snapshot = _reviewableSnapshot;
    if (_finishedCount != null || snapshot == null) {
      return;
    }
    _qualityGeneration++;
    setState(() {
      _reviewDraft = snapshot;
      _reviewParcel = identical(snapshot, _assignments?.lastSnapshot)
          ? _assignments?.lastSaved
          : null;
      _finishedCount = 1;
    });
    _discardFrameSelection();
    _smallTextPolicy.reset();
    _smallTextVariants.reset();
    _clearReading();
    _resetModels();
    _queueCamera(_releaseCamera);
  }

  void _startReading() {
    _qualityGeneration++;
    _discardFrameSelection();
    _smallTextPolicy.reset();
    _smallTextVariants.reset();
    _clearReading();
    _resetModels();
    setState(() {
      _finishedCount = null;
      _reviewDraft = null;
      _reviewParcel = null;
    });
    if (_active) {
      _queueCamera(_openCamera);
    }
  }

  Widget _buildReview(RealLabelProbeSnapshot snapshot) {
    final checksOperator = widget.selectedOperator != null;
    final issue = _reviewParcel == null ? _assignments?.operatorIssue(snapshot) : null;
    final labels = {
      'DIRECCION': 'Dirección · candidata',
      'CP': 'Código postal · detectado',
      if (snapshot.draft.fields.containsKey('PAIS'))
        'PAIS': 'País · leído en el bloque',
      'LOCALIDAD': 'Localidad · candidata',
      'MUNICIPIO': 'Municipio · de referencia (opcional)',
      'BARRIO': 'Barrio · opcional',
      'PROVINCIA': 'Provincia · de referencia (opcional)',
      'MARCA_TEXTO': 'Marca leída como texto',
    };
    return Scaffold(
      backgroundColor: RiderBizMotion.cloud,
      appBar: AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context),
        title: const Text('Revisión de lectura'),
        actions: [_captureMenu()],
      ),
      body: SafeArea(
        bottom: RiderBizActionSpacing.safeAreaBottom(context),
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 20, 20, RiderBizActionSpacing.bottom(context, fallback: 20)),
          children: [
            Text(
              checksOperator
                  ? (_reviewParcel != null ? 'Paquete registrado' : 'Lectura pendiente de registro')
                  : snapshot.accepted
                  ? snapshot.draft.postalResolution.inferred
                        ? 'Lectura aceptada · localidad propuesta'
                        : 'Lectura aceptada · dirección repetida'
                  : 'Lectura parcial · revisa los datos',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text(
              'Revisa los datos y la marca visible antes de continuar.',
            ),
            const Text(
              'Los datos opcionales que faltan no impiden aceptar la lectura.',
            ),
            const Text('País: España'),
            Text(
              'Ámbito del recorrido: ${_postalRoute.placeIds.isEmpty ? 'todas las localidades de la referencia' : '${_postalRoute.placeIds.length} seleccionadas'}',
            ),
            Text(navarraPostalMetadata['attribution'] as String),
            if (snapshot.draft.postalResolution.usedStreet)
              const Text(
                'Propuesta contrastada con el nombre de la calle. No valida el portal.',
              ),
            if (snapshot.draft.postalResolution.usedRoute)
              const Text(
                'Propuesta contrastada con las localidades seleccionadas.',
              ),
            if (snapshot.draft.postalResolution.excludedByRouteCount > 0)
              Text(
                '${snapshot.draft.postalResolution.excludedByRouteCount} alternativas del código postal quedan fuera del recorrido. Comprueba la dirección.',
              ),
            if (snapshot.draft.postalResolution.reviewCandidateCount > 0)
              const Text(
                'La tabla contiene asociaciones pendientes de validar para este código postal. No se usan para corregir automáticamente la dirección.',
              ),
            if (snapshot.draft.postalResolution.excludedByRouteCount > 0 ||
                snapshot.draft.postalResolution.reviewCandidateCount > 0)
              ExpansionTile(
                title: const Text('Ver asociaciones de la tabla'),
                children: [
                  for (final p
                      in snapshot.draft.postalResolution.sourceCandidates)
                    ListTile(
                      title: Text('${p.locality} · ${p.province}'),
                      subtitle: Text(
                        '${p.municipality}${p.requiresAddressReview ? ' · pendiente de validar' : ''}',
                      ),
                    ),
                ],
              ),
            if (snapshot.draft.postalResolution.inferred) ...[
              const SizedBox(height: 12),
              const Text(
                'Localidad y provincia propuestas por el código postal.',
              ),
              const Text(
                'Referencia de Drive · Gobierno de Navarra. Comprueba la propuesta.',
              ),
            ],
            if (snapshot.draft.postalResolution.status ==
                PostalResolutionStatus.notCovered)
              const Text(
                'Código postal sin localidad cubierta en esta referencia de Navarra. Revisa la lectura.',
              ),
            if (snapshot.draft.postalResolution.blocksAddress) ...[
              const Text(
                'La información postal necesita revisión; no hay una localidad asignada.',
              ),
              for (final candidate
                  in snapshot.draft.postalResolution.candidates)
                Text('${candidate.locality} · ${candidate.province}'),
            ],
            if (snapshot.layoutModelName != null)
              Text(
                snapshot.draft.textLayoutName != null
                    ? 'Modelo de texto: ${snapshot.draft.textLayoutName}'
                    : 'Modelo de etiqueta: ${snapshot.layoutModelName} · zonas enseñadas',
              ),
            if (_reviewParcel != null)
              Text(
                'Paquete guardado · Zona ${_reviewParcel!.zoneName}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            if (_reviewParcel == null)
              const Text('Esta lectura todavía no tiene un paquete asignado.'),
            // RB-UI-038: access to label models is withdrawn from the reader.
            const SizedBox(height: 16),
            Text(
              'Operador / marca visible',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(_operatorSummary(snapshot)),
            if (issue != null) Text(issue),
            if (snapshot.operatorEvidence.brand?.commerce == true)
              const Text(
                'Marca comercial visible. Transportista de última milla sin confirmar.',
              ),
            if (snapshot.operatorEvidence.commerceBrand != null)
              Text(
                'Marca comercial adicional: ${snapshot.operatorEvidence.commerceBrand!.name}',
              ),
            if (snapshot.operatorEvidence.conflict)
              Text(
                'Candidatos: ${snapshot.operatorEvidence.candidates.join(', ')}',
              ),
            const SizedBox(height: 16),
            for (final entry in labels.entries.where(
              (entry) => snapshot.draft.shouldShowReviewField(entry.key),
            ))
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.value,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    SelectableText(
                      snapshot.draft.fields[entry.key] ?? 'Pendiente',
                    ),
                  ],
                ),
              ),
            if (snapshot.draft.ambiguous)
              const Text(
                'Hay datos ambiguos o incompatibles. Revisa dirección, código postal y localidad.',
              ),
            if (!checksOperator)
              const Text('Transportista de última milla y código de envío: pendientes de validar.'),
            const SizedBox(height: 16),
            Text(
              '${_smallText ? 'Preparación + OCR' : 'OCR'} de la última imagen: ${snapshot.nativeMilliseconds} ms',
            ),
            Text('Detector visual: ${snapshot.visualMilliseconds} ms'),
            if (_ocrDiagnostics) const Text('Versión del lector: RB-OCR-031'),
            if (snapshot.confirmationMilliseconds != null)
              Text(
                'Repetición de dirección: ${snapshot.confirmationMilliseconds} ms',
              ),
            const SizedBox(height: 12),
            ExpansionTile(
              title: const Text('Ver todo el texto reconocido'),
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SelectableText(snapshot.draft.rawText),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _startReading,
              child: const Text('Continuar escaneo'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _readerHeader({bool loading = false}) {
    final busy = loading || _finishingLoad || _assignments?.busy == true || _assignments?.needsRetry == true;
    return ReaderHeader(key: _readerHeaderKey, leading: _captureMenu(onCamera: true),
        count: _assignments?.count ?? 0,
        operatorValue: widget.operatorSelectorBuilder?.call(busy) ?? Text(widget.selectedOperator?.call() ?? '—'));
  }

  @override
  Widget build(BuildContext context) {
    final draftReview = _reviewDraft;
    if (draftReview != null) {
      return _buildReview(draftReview);
    }
    if (!_assignmentReady) {
      return Scaffold(
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _readerHeader(loading: true),
          Expanded(child: Center(
          child: _assignmentLoadError == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_assignmentLoadError!),
                    TextButton(
                      onPressed: _loadAssignments,
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
        )),
        ]),
      );
    }
    if (!_zones.any((z) => z.placeKeys.isNotEmpty)) {
      return Scaffold(
        appBar: AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context),
          title: const Text('Captura de paquetes'),
          actions: [_captureMenu()],
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.inventory_2_outlined, size: 48),
                const SizedBox(height: 16),
                const Text(
                  'Configura las zonas de tu vehículo y las localidades que corresponden a cada una. Después, la asignación será automática.',
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => _captureSettings('zones'),
                  child: const Text('Configurar zonas'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final camera = _camera;
    final latest = _session.latest;
    final offer = _partialOffer;
    // Incomplete OCR observations are normal while moving between packages.
    // Only actionable storage/camera failures interrupt the camera overlay.
    final notice = _assignments?.error ?? _cameraError ?? _session.error;
    // DEC-2026-003: no «Paquete ya leído» for the label that was just saved
    // and has not left the camera yet; only when it is shown again later.
    final repeated =
        _confirmationParcel == null && _labelLeftSinceSave &&
        (_assignments?.isKnownPiece(latest) == true ||
         _assignments?.canRegisterAnother(latest) == true);
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_active && camera != null && camera.value.isInitialized)
            _buildCameraPreview(camera)
          else
            const Center(
              child: Text(
                'Esperando la cámara…',
                style: TextStyle(color: Colors.white),
              ),
            ),
          SafeArea(
              top: false,
              bottom: RiderBizActionSpacing.safeAreaBottom(context),
              child: Padding(
                padding: EdgeInsets.only(bottom: RiderBizActionSpacing.bottom(context, fallback: 16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _readerHeader(),
                    Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Stack(fit: StackFit.expand, children: [
            if (!_mismatchDialogOpen) ...[
            if (_zoneNoticeParcel != null)
              Positioned(
                top: 4,
                right: 0,
                child: SizedBox.square(
                  dimension: (MediaQuery.sizeOf(context).shortestSide * .28)
                      .clamp(84.0, 128.0),
                  child: AnimatedZoneBadge(
                    readingReference: _zoneNoticeParcel!.id,
                    zoneIdentifier: _zoneNoticeParcel!.zoneName,
                    persistent: _zoneBadgePersistent,
                    zoneColor: _zoneBadgePersistent
                        ? widget.zoneColorOf?.call(_zoneNoticeParcel!.zoneName)
                        : null,
                  ),
                ),
              ),
                      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OcrLightControl(
                        mode: _lightMode,
                        isOn: _torchOn,
                        available: !_lightUnavailable,
                        enabled:
                            _autoLight &&
                            camera != null &&
                            camera.value.isInitialized,
                        onChanged: _changeLightMode,
                      ),
                    ),
                    const Spacer(),
                    if (notice != null && notice != CaptureAssignmentController.operatorMismatchMessage)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Material(
                          color: RiderBizMotion.error,
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                notice,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: RiderBizMotion.cloud),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_ocrDiagnostics && !_guidedRecipientEnabled)
                      Text(
                        _dhlZoneStatus,
                        style: const TextStyle(
                          color: RiderBizMotion.cloud,
                          fontSize: 11,
                        ),
                      ),
                    if (_assignments?.needsRetry == true) ...[
                      FilledButton(
                        onPressed: () async {
                          final assignments = _assignments!;
                          await assignments.retry();
                          if (mounted && assignments.error == CaptureAssignmentController.operatorMismatchMessage) {
                            await _showMismatch(assignments.pendingSnapshot!);
                          }
                        },
                        child: const Text('Reintentar guardado'),
                      ),
                      TextButton(
                        onPressed: () {
                          _assignments!.readAgain();
                          _clearReading();
                        },
                        child: const Text('Volver a leer'),
                      ),
                    ],
                    if (offer != null && !_completing && _assignments?.needsRetry != true && identical(offer, latest))
                      FilledButton.tonal(
                        onPressed: () => _completePartial(offer),
                        child: const Text('Lectura incompleta · Completar datos'),
                      ),
                    if (_confirmationParcel == null && _assignments?.canRegisterAnother(latest) == true)
                      TextButton(
                        onPressed: () => unawaited(
                          _assignments!.registerAnother(_session.latest),
                        ),
                        child: const Text(
                          'Registrar otro paquete con estos datos',
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (_cameraError != null)
                      FilledButton(
                        onPressed: () {
                          _setCameraError(null);
                          _queueCamera(() async {
                            await _releaseCamera();
                            await _openCamera();
                          });
                        },
                        child: const Text('Reintentar cámara'),
                      )
                    else
                      FilledButton(
                        key: const Key('reading-finish-load'),
                        onPressed: _finishingLoad || _assignments?.busy == true ||
                            _assignments?.needsRetry == true || (_assignments?.count ?? 0) == 0
                          ? null
                          : widget.onLoadFinished == null ? _finishReading : _finishLoad,
                        child: Text(_finishingLoad ? 'Finalizando…' : 'Finalizar lectura'),
                      ),
                      ]),
                      ],
                      ]))),
                  ],
                ),
              ),
            ),
            if (!_mismatchDialogOpen) Align(
              alignment: const Alignment(0, -.08),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: AnimatedReadingFeedback(
                    // «Leído» now lives in the strip under the reading box;
                    // this centred notice is only for «Paquete ya leído».
                    reference:
                        repeated ? 'repeat:${latest?.draft.addressKey}:${latest?.pieceKey}' : null,
                    operatorName: null,
                    repeated: repeated,
                    successTitle: 'Leído',
                    successSubtitle: () {
                      final fields = _assignments?.lastSnapshot?.draft.fields ?? const <String, String>{};
                      // A doubtful floor («10» for «1D») is never shown as certain.
                      final doubt = doubtfulFloor(addressPattern(fields['DIRECCION'] ?? '').floor);
                      // Already chosen by the rider with one tap: no warning.
                      if (doubt != null && _askedFloorFor == null) {
                        return 'Revisa el piso en la etiqueta: ¿$doubt? · Siguiente paquete';
                      }
                      return fields['CP_DEDUCIDO'] == '1'
                          ? 'CP deducido de la dirección · Siguiente paquete' : 'Siguiente paquete';
                    }(),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The region uses the same upright camera coordinate space as the crop. It
/// lives inside CoverCameraPreview so display cropping cannot shift the box.
class _DhlRecipientRegionPainter extends CustomPainter {
  const _DhlRecipientRegionPainter(this.region);
  final LabelRegion region;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTRB(
        region.x * size.width,
        region.y * size.height,
        region.right * size.width,
        region.bottom * size.height,
      ),
      Paint()
        ..color = RiderBizMotion.aqua
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_DhlRecipientRegionPainter oldDelegate) =>
      oldDelegate.region != region;
}

enum _MapGate { wait, save, correct }

class _MapCheck {
  _MapCheck(this.startedAt);
  final int startedAt;
  bool done = false, asked = false, exact = false, candidatesDone = false, searching = false;
  bool byStreetList = false;
  bool? found;
  List<StopCandidate> candidates = const [];
  String? auto;
  RealLabelProbeSnapshot? snapshot;
}
