import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_ocr_session.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_identifier.dart';

const fixture = '''
RIDERBIZ PRUEBA SINTETICA
OPERADOR: ALFA
PAQUETE: SYN-000001
DESTINATARIO: PERSONA SINTETICA A
DIRECCION: VIA SINTETICA 12
LOCALIDAD: LOCALIDAD SINTETICA
PAIS: ES
CP: 00000
UNIDAD: 2 A
''';

LabelOcrFrame frame() => LabelOcrFrame(
  bytes: Uint8List.fromList([1, 2, 3, 4, 5, 6]),
  width: 2,
  height: 2,
  bytesPerRow: 2,
  rotation: 0,
  format: LabelFrameFormat.nv21,
);

void main() {
  const parser = SyntheticLabelTextParser();

  test('extracts authorized fields and reuses operator identification', () {
    final draft = parser.parse(
      fixture.replaceAll('PERSONA SINTETICA A', 'PERSONA SINTÉTICA A'),
    );
    expect(draft.fields['DESTINATARIO'], 'PERSONA SINTÉTICA A');
    expect(draft.fields['DIRECCION'], 'VIA SINTETICA 12');
    expect(draft.fields['PAQUETE'], 'SYN-000001');
    expect(draft.fields, hasLength(8));
    expect(draft.issues, isEmpty);
    expect(draft.operatorIdentification.operatorId, 'OP-SYN-ALFA');
    expect(() => draft.fields.clear(), throwsUnsupportedError);
    expect(() => draft.issues.clear(), throwsUnsupportedError);
  });

  test('reports missing fields and ignores unauthorized keys', () {
    final draft = parser.parse(
      '${fixture.replaceAll('CP: 00000\n', '')}DATO_NO_AUTORIZADO: OMITIR\n',
    );
    expect(draft.issues, contains('Dato pendiente: CP.'));
    expect(draft.fields.containsKey('DATO_NO_AUTORIZADO'), isFalse);
  });

  test('duplicate fields are removed instead of silently choosing a value', () {
    final draft = parser.parse('$fixture\nOPERADOR: BETA');
    expect(draft.fields.containsKey('OPERADOR'), isFalse);
    expect(
      draft.issues.any(
        (issue) => issue.startsWith('Campo repetido: OPERADOR.'),
      ),
      isTrue,
    );
    expect(
      draft.operatorIdentification.status,
      OperatorIdentificationStatus.unknown,
    );
  });

  test('ambiguous operator and unsupported fixture values require review', () {
    final draft = parser.parse(
      fixture
          .replaceAll('OPERADOR: ALFA', 'OPERADOR: ALFA BETA')
          .replaceAll('PAIS: ES', 'PAIS: ZZ')
          .replaceAll('CP: 00000', 'CP: 99999')
          .replaceAll('SYN-000001', 'UNKNOWN'),
    );
    expect(
      draft.operatorIdentification.status,
      OperatorIdentificationStatus.lowConfidence,
    );
    expect(draft.issues, hasLength(4));
  });

  test('rejects missing marker, multiple labels and oversized OCR text', () {
    for (final text in [
      '',
      'TEXTO DE PRUEBA',
      '$fixture\n$fixture',
      List.filled(8001, 'X').join(),
    ]) {
      expect(
        () => parser.parse(text),
        throwsA(
          isA<FormatException>().having(
            (error) => error.source,
            'source',
            isNull,
          ),
        ),
      );
    }
  });

  test('successful recognition clears its owned frame buffer', () async {
    final port = _FakeRecognizer(() async => fixture);
    final session = LabelOcrSession(port);
    addTearDown(session.dispose);
    final image = frame();
    await session.recognize(image);
    expect(session.draft?.fields['PAQUETE'], 'SYN-000001');
    expect(session.error, isNull);
    expect(session.isBusy, isFalse);
    expect(image.bytes, everyElement(0));
  });

  test('a second frame is discarded while recognition is pending', () async {
    final completer = Completer<String>();
    final port = _FakeRecognizer(() => completer.future);
    final session = LabelOcrSession(port);
    addTearDown(session.dispose);
    final first = frame();
    final pending = session.recognize(first);
    final second = frame();
    await session.recognize(second);
    expect(port.calls, 1);
    expect(second.bytes, everyElement(0));
    completer.complete(fixture);
    await pending;
    expect(first.bytes, everyElement(0));
  });

  test(
    'clearing the session ignores a late result and allows another read',
    () async {
      final completer = Completer<String>();
      var first = true;
      final port = _FakeRecognizer(() {
        if (first) {
          first = false;
          return completer.future;
        }
        return Future<String>.value(fixture);
      });
      final session = LabelOcrSession(port);
      addTearDown(session.dispose);
      final pending = session.recognize(frame());
      session.clear();
      completer.complete(fixture);
      await pending;
      expect(session.draft, isNull);
      expect(session.isBusy, isFalse);
      await session.recognize(frame());
      expect(session.draft, isNotNull);
      session.clear();
      expect(session.draft, isNull);
    },
  );

  test('native failures are sanitized and buffers are cleared', () async {
    final port = _FakeRecognizer(
      () async => throw StateError('INTERNAL-SYNTHETIC-DETAIL'),
    );
    final session = LabelOcrSession(port);
    addTearDown(session.dispose);
    final image = frame();
    await session.recognize(image);
    expect(session.draft, isNull);
    expect(session.error, 'No se pudo reconocer el texto. Inténtalo de nuevo.');
    expect(image.bytes, everyElement(0));
  });

  test(
    'disposing ignores late OCR and closes recognizer after processing',
    () async {
      final completer = Completer<String>();
      final port = _FakeRecognizer(() => completer.future);
      final session = LabelOcrSession(port);
      final image = frame();
      final pending = session.recognize(image);
      session.dispose();
      expect(port.closed.isCompleted, isFalse);
      completer.complete(fixture);
      await pending;
      await port.closed.future;
      expect(session.draft, isNull);
      expect(image.bytes, everyElement(0));
    },
  );
}

class _FakeRecognizer implements LabelTextRecognitionPort {
  _FakeRecognizer(this.callback);
  final Future<String> Function() callback;
  final closed = Completer<void>();
  int calls = 0;

  @override
  Future<String> recognize(LabelOcrFrame frame) {
    calls++;
    return callback();
  }

  @override
  Future<void> close() async {
    if (!closed.isCompleted) closed.complete();
  }
}
