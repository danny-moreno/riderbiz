import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/team/team_pairing.dart';
import 'package:riderbiz_mobile/features/team/team_screen.dart';
import 'package:qr_flutter/qr_flutter.dart';

class FixtureGateway implements TeamPairingGateway {
  int issued = 0;
  int confirmed = 0;
  String? scannedToken;
  @override
  Future<TeamJoinTicket> issueWorkerTicket() async {
    issued++;
    return TeamJoinTicket(
      token: 'a' * 40,
      expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 2)),
    );
  }

  @override
  Future<TeamJoinPreview> previewWorker(String token) async {
    scannedToken = token;
    return TeamJoinPreview(
      requestId: 'fixture-request',
      workerName: 'Empleado ficticio',
      expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 1)),
    );
  }

  @override
  Future<void> confirmWorker(String requestId) async {
    confirmed++;
  }
}

void main() {
  test(
    'only versioned opaque team tickets accepted; no identity or role in QR',
    () {
      final ticket = TeamJoinTicket(
        token: 'a' * 40,
        expiresAt: DateTime.utc(2027),
      );
      expect(TeamJoinTicket.parseQr(ticket.qrValue), 'a' * 40);
      for (final raw in [
        'https://evil.test',
        'riderbiz://team/join?v=2&ticket=${'a' * 40}',
        '${ticket.qrValue}&role=owner',
        '${ticket.qrValue}&ticket=${'b' * 40}',
        '${ticket.qrValue}#password',
        'riderbiz://team/join?v=1&ticket=short',
      ]) {
        expect(() => TeamJoinTicket.parseQr(raw), throwsFormatException);
      }
    },
  );
  testWidgets(
    'basic worker generates QR; displaying QR does not claim linked',
    (tester) async {
      final gateway = FixtureGateway();
      await tester.pumpWidget(
        MaterialApp(
          home: TeamScreen(
            presentation: AccountPresentation.employee,
            gateway: gateway,
          ),
        ),
      );
      await tester.tap(find.text('Generar mi QR'));
      await tester.pumpAndSettle();
      expect(gateway.issued, 1);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.textContaining('Trabajador enlazado'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('unconfigured backend never fakes a QR or successful pairing', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TeamScreen(presentation: AccountPresentation.employee),
      ),
    );
    await tester.tap(find.text('Generar mi QR'));
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsNothing);
    expect(find.textContaining('Enlace pendiente'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('owner scans worker QR then explicitly confirms before pairing', (
    tester,
  ) async {
    final gateway = FixtureGateway();
    await tester.pumpWidget(
      MaterialApp(
        home: TeamScreen(
          presentation: AccountPresentation.owner,
          gateway: gateway,
          readQr: (_) async => TeamJoinTicket(
            token: 'a' * 40,
            expiresAt: DateTime.utc(2027),
          ).qrValue,
        ),
      ),
    );
    await tester.tap(find.text('Añadir repartidor'));
    await tester.pumpAndSettle();
    expect(gateway.scannedToken, 'a' * 40);
    expect(gateway.confirmed, 0);
    expect(find.textContaining('Empleado ficticio'), findsOneWidget);
    await tester.tap(find.text('Confirmar enlace'));
    await tester.pumpAndSettle();
    expect(gateway.confirmed, 1);
    expect(find.textContaining('Trabajador enlazado'), findsOneWidget);
  });
  testWidgets('cancelling preview leaves accounts unlinked', (tester) async {
    final gateway = FixtureGateway();
    await tester.pumpWidget(
      MaterialApp(
        home: TeamScreen(
          presentation: AccountPresentation.owner,
          gateway: gateway,
          readQr: (_) async => TeamJoinTicket(
            token: 'a' * 40,
            expiresAt: DateTime.utc(2027),
          ).qrValue,
        ),
      ),
    );
    await tester.tap(find.text('Añadir repartidor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(gateway.confirmed, 0);
    expect(find.textContaining('Trabajador enlazado'), findsNothing);
  });
}
