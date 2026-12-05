import '../postal/street_rule_e.dart' show canonicalStopStreet;
import '../../theme/riderbiz_more_menu.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../data/local/capture_assignment_database.dart';
import '../../real_label_probe_main.dart';
import '../capture_assignment/capture_assignment_store.dart';
import '../capture_assignment/load_zone_sync.dart';
import '../label_models/label_models_screen.dart';
import '../label_ocr/ocr_light_policy.dart';
import '../postal/persistent_postal_scope.dart';
import '../postal/postal_resolver.dart';
import 'load_announcement.dart';
import 'parcel_observations.dart';
import 'workspace_store.dart';

Map<String, dynamic> capturedParcelJob(CaptureParcel parcel) => {
  'id': 'OCR-${parcel.id}',
  'captureId': parcel.id,
  'loadId': parcel.loadId,
  'kind': 'delivery',
  'status': 'pending', 'zone': parcel.zoneName, 'captureZoneId': parcel.zoneId,
  'stop':
      'ADDRESS:${parcel.countryCode}:${parcel.postalCode}:${parcel.placeId}:${canonicalStopStreet(parcel.street)}',
  'address': parcel.street,
  'cp': parcel.postalCode,
  'locality': parcel.locality,
  'country': parcel.countryCode,
  'visibleBrandId': parcel.visibleBrandId,
  'visibleBrand': parcel.visibleBrandName,
  'capturedAt': parcel.capturedAt.toIso8601String(), 'fixture': false,
  'observationsEnabled': false, 'observations': '',
  // Address coordinates and last-mile carrier are intentionally not inferred from CP or logo.
};

Future<void> reconcileCaptureLoad(CaptureAssignmentDatabase database, WorkspaceStore workspace) =>
    database.retireClosedLoad(workspace.workdayClosures.map((c) => c['id']).whereType<String>().toSet());

List<Map<String, dynamic>> preparationCaptureJobs(WorkspaceStore workspace, List<CaptureParcel> parcels) {
  final imported = {for (final job in workspace.jobs) job['captureId']: job};
  return [for (final parcel in parcels)
    imported[parcel.id] ?? {...capturedParcelJob(parcel), ...workspace.captureOperator(parcel.id),
      ...workspace.captureObservation(parcel.id)},
  ];
}

Future<void> importConfirmedCaptures(
  WorkspaceStore workspace,
  List<CaptureParcel> parcels,
  String loadId,
) async {
  if (parcels.isEmpty) return;
  final routeId = 'OCR-LOAD-$loadId';
  final current = workspace.setup['workRouteId'] == routeId
      ? workspace.jobs
      : <Map<String, dynamic>>[];
  final byId = {for (final job in current) job['id']: job};
  for (final parcel in parcels) {
    final job = {...capturedParcelJob(parcel), ...workspace.captureOperator(parcel.id),
      ...workspace.captureObservation(parcel.id)};
    byId.putIfAbsent(job['id'], () => job);
  }
  await workspace.replaceWorkload(byId.values.toList(), routeId);
  await workspace.clearCaptureObservations(parcels.map((parcel) => parcel.id));
}

class ApprovedOcrCapture extends StatefulWidget {
  const ApprovedOcrCapture({
    required this.workspace,
    required this.onFinished,
    this.captureDatabase,
    this.operatorSelectorBuilder,
    this.operators = const [],
    this.onSelectOperator,
    this.onAddOperator,
    this.operatorChangePending,
    super.key,
  });
  final CaptureAssignmentDatabase? captureDatabase;
  final WorkspaceStore workspace;
  final bool Function()? operatorChangePending;
  final Widget Function(bool busy)? operatorSelectorBuilder;
  final List<({String id, String name})> operators;
  final Future<void> Function(String id)? onSelectOperator;
  final Future<bool> Function(String suggestedName)? onAddOperator;
  final VoidCallback onFinished;
  @override
  State<ApprovedOcrCapture> createState() => _ApprovedOcrCaptureState();
}

class _ApprovedOcrCaptureState extends State<ApprovedOcrCapture> {
  late final _database = widget.captureDatabase ?? CaptureAssignmentDatabase();
  CaptureAssignmentStore? _store;
  Future<void>? _ready;
  final _voice = RiderVoice();

  @override
  void initState() {
    super.initState();
    if (widget.workspace.sound) unawaited(_voice.warmUp());
  }

  @override
  void dispose() {
    unawaited(_voice.stop());
    if (widget.captureDatabase == null) unawaited(_database.close());
    super.dispose();
  }

  /// RB-RUTA-040 P2: books the fixed ID of the stop and says where the
  /// package goes in the van, while the rider still holds it.
  Future<String?> _placement(CaptureParcel parcel) async {
    final stop = capturedParcelJob(parcel)['stop'] as String;
    final booked = await widget.workspace.reserveStopCode(
      routeId: 'OCR-LOAD-${parcel.loadId}',
      stopKey: stop,
      zone: parcel.zoneName,
      captureId: parcel.id,
    );
    final slot = vehicleSlotFor(widget.workspace.zones, parcel.zoneName);
    if (widget.workspace.sound) {
      unawaited(_voice.say(spokenPlacement(booked.code, slot, piece: booked.piece)));
    }
    return placementLine(booked.code, slot, piece: booked.piece);
  }

  Future<void> _prepare(PostalCatalog catalog) async {
    final store = _store = CaptureAssignmentStore(
      database: _database,
      catalog: catalog,
    );
    await reconcileCaptureLoad(_database, widget.workspace);
    final existing = await store.zones();
    // Preserve authoritative pre-existing assignments. New zones only use exact
    // municipality + postcode matches; neighborhood candidates do not certify boundaries.
    if (existing.isNotEmpty) return;
    final areas = (widget.workspace.setup['areas'] as List? ?? []).cast<Map>();
    final used = <String>{};
    await _database.transaction(() async {
      for (final zone in widget.workspace.zones) {
        final keys = <String>{};
        for (final area in areas.where(
          (a) => (zone['areaIds'] as List).contains(a['id']),
        )) {
          // Municipalities by name and postcode; postcode areas of the map
          // (05/12/2026) with their own localities.
          keys.addAll(captureKeysForArea(catalog, area));
        }
        if (keys.isEmpty || keys.intersection(used).isNotEmpty) continue;
        await store.saveZone(name: zone['label'] as String, placeKeys: keys);
        used.addAll(keys);
      }
    });
  }

  Future<void> _finish() async {
    final store = _store!;
    final load = await store.activeLoad();
    final parcels = await store.parcels(load.id);
    await importConfirmedCaptures(widget.workspace, parcels, load.id);
    if (mounted) widget.onFinished();
  }

  @override
  Widget build(BuildContext context) {
    if (!Platform.isAndroid) {
      return Scaffold(
        appBar: AppBar(actions: [const RiderBizMoreMenu()], title: const Text('Lectura de paquetes')),
        body: const Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'El lector recuperado está validado para Android. La validación de cámara en otras plataformas sigue pendiente.',
          ),
        ),
      );
    }
    return LabelModelsHost(
      builder: (models, persist) => PersistentPostalScope(
        builder: (context, catalog, profile, save) {
          _ready ??= _prepare(catalog);
          return FutureBuilder<void>(
            future: _ready,
            builder: (context, result) {
              if (result.hasError) {
                return Scaffold(
                  body: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'No se pudieron recuperar las zonas del lector. No se han borrado los paquetes.',
                        ),
                        TextButton(
                          onPressed: () {
                            final retry = _prepare(catalog);
                            setState(() {
                              _ready = retry;
                            });
                          },
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              if (result.connectionState != ConnectionState.done) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              return RealLabelOcrProbeScreen(
                postalCatalog: catalog,
                initialPostalRoute: profile,
                onPostalRouteChanged: save,
                labelModels: models,
                onLabelModelsChanged: persist,
                assignmentStore: _store,
                selectedOperatorId: widget.workspace.readingOperatorId,
                selectedOperator: () => widget.operatorChangePending?.call() == true ||
                        widget.workspace.readingOperatorId == null
                    ? null : widget.workspace.readingOperatorName,
                beforeCaptureSaved: widget.workspace.bindCaptureOperator,
                operatorSelectorBuilder: widget.operatorSelectorBuilder,
                operators: widget.operators,
                onSelectOperator: widget.onSelectOperator,
                onAddOperator: widget.onAddOperator,
                onLoadFinished: _finish,
                placementOf: _placement,
                // RB-RUTA-041: observations noted while reading, 2 taps.
                readingTrailing: (parcel) => ListenableBuilder(
                  listenable: widget.workspace,
                  builder: (context, _) {
                    final note = widget.workspace.captureObservation(parcel.id);
                    final tags = [for (final t in note['observationTags'] as List? ?? const []) '$t'];
                    final text = note['observations'] as String? ?? '';
                    final window = ParcelWindow.of(note);
                    return ParcelObservationButton(
                      filled: tags.isNotEmpty || text.isNotEmpty || window != null,
                      onPressed: () async {
                        final result = await showParcelObservationSheet(context, tags: tags, text: text,
                            window: window, pickup: widget.workspace.readingPickups);
                        if (result == null) return;
                        try {
                          await widget.workspace.setCaptureObservation(parcel.id, result.tags, result.text,
                              window: result.window);
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                                content: Text('No se pudo guardar la observación. Reintenta.')));
                          }
                        }
                      },
                    );
                  }),
                zoneColorOf: (name) {
                  for (final zone in widget.workspace.zones) {
                    final label = '${zone['label'] ?? zone['name'] ?? ''}'.trim().toUpperCase();
                    if (label == name.trim().toUpperCase() && zone['color'] is int) return Color(zone['color'] as int);
                  }
                  return null;
                },
                initialLightMode: widget.workspace.autoLight
                    ? OcrLightMode.auto
                    : OcrLightMode.off,
                soundEnabled: widget.workspace.sound,
                hapticEnabled: widget.workspace.haptic,
              );
            },
          );
        },
      ),
    );
  }
}
