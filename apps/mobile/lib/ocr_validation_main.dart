import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'features/label_ocr/label_ocr_session.dart';
import 'features/label_ocr/continuous_label_ocr_session.dart';
import 'features/label_ocr/mlkit_label_text_recognizer.dart';
import 'features/label_ocr/ocr_frame_selection_window.dart';
import 'features/label_ocr/label_capture_layout.dart';
import 'features/label_ocr/ocr_capture_pacing.dart';
import 'features/label_ocr/ocr_image_quality.dart';
import 'features/label_ocr/ocr_fast_input.dart';
import 'features/label_ocr/ocr_light_policy.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const enabled = bool.fromEnvironment('ENABLE_SYNTHETIC_OCR');
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00AEA6)),
      ),
      home: enabled && Platform.isAndroid
          ? const ContinuousSyntheticLabelOcrScreen()
          : const Scaffold(
              body: Center(
                child: Text(
                  'Prueba OCR disponible en Android con ENABLE_SYNTHETIC_OCR=true.',
                ),
              ),
            ),
    ),
  );
}

class ContinuousSyntheticLabelOcrScreen extends StatefulWidget {
  const ContinuousSyntheticLabelOcrScreen({super.key});

  @override
  State<ContinuousSyntheticLabelOcrScreen> createState() =>
      _ContinuousSyntheticLabelOcrScreenState();
}

class _ContinuousSyntheticLabelOcrScreenState
    extends State<ContinuousSyntheticLabelOcrScreen>
    with WidgetsBindingObserver {
  late final ContinuousLabelOcrSession _session;
  CameraController? _camera;
  Future<void> _cameraQueue = Future<void>.value();
  final Stopwatch _frameClock = Stopwatch()..start();
  int _nextFrameAt = 0;
  String? _cameraError;
  bool _active = true;
  bool _disposed = false;
  int? _finishedCount;
  static const _ocrDiagnostics = bool.fromEnvironment('OCR_DIAGNOSTICS');
  bool _configuringLabelCamera = false;
  static const _directFrames = bool.fromEnvironment('OCR_DIRECT_FRAMES');
  static const _highDetail = bool.fromEnvironment('OCR_HIGH_DETAIL');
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
    _session = ContinuousLabelOcrSession(MlKitLabelTextRecognizer());
    _queueCamera(_openCamera);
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

  void _setCameraError(String? message) {
    if (!mounted || _disposed || _cameraError == message) {
      return;
    }
    setState(() => _cameraError = message);
  }

  Future<void> _openCamera() async {
    if (!_active || _disposed || _finishedCount != null) {
      return;
    }
    final cameras = await availableCameras();
    if (!_active || _disposed || _finishedCount != null) {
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
    _lightMode = OcrLightMode.auto;
    _lightPolicy.reset();
    _autoLightDesired = false;
    _torchOn = false;
    _lightUnavailable = false;
    _lightTarget = null;
    _camera = camera;
    await camera.initialize();
    if (!_active || _disposed || _finishedCount != null) {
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
    if (!_active || _disposed || _finishedCount != null) {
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
        'OCR_CAMERA focus_supported=$focusPointSupported '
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
    _qualityGeneration++;
    _discardFrameSelection();
    _session.clear();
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
      'OCR_OPTIONS temporal_fields=$temporalFields '
      'fast_capture=$_fastCapture '
      'direct_interval_ms=${_capturePacing.minimumIntervalMilliseconds} '
      'visible_fixture_gate=$visibleFixtureGate '
      'luma_enhancement=$_enhanceLuma direct_frames=$_directFrames '
      'auto_light=$_autoLight fast_input=$_fastInput',
    );
    final plane = image.planes.single;
    debugPrint(
      'OCR_FRAME width=${image.width} height=${image.height} '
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
            'OCR_LIGHT supported=true on=$latest mode=${_lightMode.name}',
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
          debugPrint('OCR_LIGHT supported=false');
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
    if (!_autoLight || _lightMode != OcrLightMode.auto || _lightUnavailable) {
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
      final desired = _lightPolicy.observe(
        luma70: sample.percentile70,
        nowMilliseconds: _frameClock.elapsedMilliseconds,
      );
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
        _qualitySchedule.takeNext(enabled: _enhanceLuma) ==
        OcrFrameVariant.localContrast;
    try {
      if (_fastInput &&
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
      } else if (!_fastInput && enhance) {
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
      if (_ocrDiagnostics &&
          (_fastInput || _qualitySamples <= 3 || _qualitySamples % 10 == 0)) {
        final elapsed = clock.elapsedMilliseconds;
        debugPrint(
          'OCR_PREPROCESS sample=$_qualitySamples variant=$variant elapsed_ms=$elapsed',
        );
        if (_fastInput) {
          final input = processed ?? original;
          debugPrint(
            'OCR_INPUT sample=$_qualitySamples '
            'at_ms=${_frameClock.elapsedMilliseconds} '
            'width=${input.width} height=${input.height} '
            'detail=$detail rotation=${input.rotation}',
          );
        }
      }
      if (_canUseCamera(camera, generation) && !_session.isBusy) {
        final beforeCount = _session.acceptedCount;
        await _session.recognize(processed ?? original);
        if (_fastInput &&
            _ocrDiagnostics &&
            _canUseCamera(camera, generation)) {
          debugPrint(
            'OCR_PIPELINE sample=$_qualitySamples '
            'at_ms=${_frameClock.elapsedMilliseconds} '
            'elapsed_ms=${clock.elapsedMilliseconds} '
            'count_delta=${_session.acceptedCount - beforeCount}',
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
    if (!_active ||
        _disposed ||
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
    _session.dispose();
    _queueCamera(_releaseCamera);
    super.dispose();
  }

  String? get _captureTestZone {
    const configured = String.fromEnvironment('SYNTHETIC_OCR_ZONE');
    final zone = configured.trim().toUpperCase();
    return RegExp(r'^[A-Z0-9-]{1,8}$').hasMatch(zone) ? zone : null;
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
        return CoverCameraPreview(
          aspectRatio: landscape ? value.aspectRatio : 1 / value.aspectRatio,
          child: CameraPreview(camera),
        );
      },
    );
  }

  void _finishReading() {
    if (_finishedCount != null) {
      return;
    }
    _qualityGeneration++;
    final count = _session.acceptedCount;
    setState(() => _finishedCount = count);
    _discardFrameSelection();
    _session.clear();
    _queueCamera(_releaseCamera);
  }

  void _startReading() {
    _qualityGeneration++;
    _discardFrameSelection();
    _session.clear();
    setState(() => _finishedCount = null);
    if (_active) {
      _queueCamera(_openCamera);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _session,
    builder: (context, _) {
      final finished = _finishedCount;
      if (finished != null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Resumen de lectura')),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check_circle_outline, size: 56),
                    const SizedBox(height: 16),
                    Text(
                      'Lectura finalizada',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Etiquetas leídas en esta prueba: $finished',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _startReading,
                      child: const Text('Nueva prueba'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      final camera = _camera;
      final confirmation = _session.confirmation;
      return Scaffold(
        backgroundColor: Colors.black,
        body: LabelCaptureLayout(
          preview: _active && camera != null && camera.value.isInitialized
              ? _buildCameraPreview(camera)
              : const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Esperando la cámara…',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
          count: _session.acceptedCount,
          lightMode: _lightMode,
          lightOn: _torchOn,
          lightAvailable: !_lightUnavailable,
          onLightModeChanged:
              _autoLight &&
                  _active &&
                  camera != null &&
                  camera.value.isInitialized
              ? _changeLightMode
              : null,
          reference: confirmation?.fields['PAQUETE'],
          operatorName: confirmation?.fields['OPERADOR'],
          zoneIdentifier: _captureTestZone,
          zoneIsSynthetic: _captureTestZone != null,
          notice: _session.notice,
          cameraError: _cameraError,
          onFinish: _finishReading,
          onRetryCamera: () {
            _setCameraError(null);
            _queueCamera(() async {
              await _releaseCamera();
              await _openCamera();
            });
          },
        ),
      );
    },
  );
}
