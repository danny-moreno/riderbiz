import 'package:drift/drift.dart';

import '../../data/local/riderbiz_database.dart';
import 'operator_tariff_service.dart';

enum OperatorDuration { today, days, permanent }

/// Calendar days in the device's local time, with an exclusive end boundary.
/// Constructing midnight also handles daylight-saving days of 23 or 25 hours.
DateTime? operatorAvailabilityEnd(
  DateTime now,
  OperatorDuration duration, {
  int days = 1,
}) {
  if (duration == OperatorDuration.permanent) return null;
  final count = duration == OperatorDuration.today ? 1 : days;
  if (count < 1 || count > 3650) {
    throw ArgumentError.value(days, 'days');
  }
  final local = now.toLocal();
  return DateTime(local.year, local.month, local.day + count).toUtc();
}

String _operatorName(String value) => value.trim().replaceAll(RegExp(r'\s+'), ' ');

bool _sameEnd(DateTime? first, DateTime? second) => first == null
    ? second == null
    : second != null && first.isAtSameMomentAs(second);

class AddOperatorRequest {
  AddOperatorRequest({
    required this.id,
    required String name,
    required this.deliveryMinor,
    required this.pickupMinor,
    required DateTime at,
    required OperatorDuration duration,
    int days = 1,
    this.pricesIncludeVat = false,
  }) : name = _operatorName(name),
       validFrom = DateTime.fromMillisecondsSinceEpoch(
         at.millisecondsSinceEpoch ~/ 1000 * 1000, isUtc: true,
       ),
       validUntil = operatorAvailabilityEnd(at, duration, days: days);

  final String id, name;
  final int deliveryMinor, pickupMinor;
  /// «Tus precios son: Sin IVA · Con IVA» (Danny, 05-12-2026).
  final bool pricesIncludeVat;
  final DateTime validFrom;
  final DateTime? validUntil;
}

class OperatorAlreadyConfigured implements Exception {
  const OperatorAlreadyConfigured();
}

/// Uses the existing operator/tariff database. No new database or schema.
/// Expiration prevents future pricing; historical prices are never rewritten.
class AddOperatorService {
  const AddOperatorService(this.database);
  final RiderBizDatabase database;

  Future<void> save(AddOperatorRequest request) async {
    if (request.id.trim().isEmpty || request.name.isEmpty ||
        request.name.length > 120 || request.deliveryMinor <= 0 ||
        request.pickupMinor < 0 || request.deliveryMinor > 999999999 ||
        request.pickupMinor > 999999999 ||
        (request.validUntil != null &&
            !request.validUntil!.isAfter(request.validFrom))) {
      throw ArgumentError('Invalid operator configuration');
    }
    await database.transaction(() async {
      final previousAttempt = await (database.select(database.operatorTariffs)
            ..where((row) => row.id.equals(request.id)))
          .getSingleOrNull();
      final operators = await database.select(database.logisticsOperators).get();
      if (previousAttempt != null) {
        final owner = operators.where(
          (row) => row.id == previousAttempt.operatorId,
        ).firstOrNull;
        if (owner == null ||
            _operatorName(owner.name).toLowerCase() != request.name.toLowerCase() ||
            previousAttempt.unitPriceMinor != request.deliveryMinor ||
            previousAttempt.pickupUnitPriceMinor != request.pickupMinor ||
            previousAttempt.pricesIncludeVat != request.pricesIncludeVat ||
            previousAttempt.currency != 'EUR' ||
            !previousAttempt.validFrom.isAtSameMomentAs(request.validFrom) ||
            !_sameEnd(previousAttempt.validUntil, request.validUntil)) {
          throw StateError('An existing request cannot change its values');
        }
        return;
      }
      final existing = operators.where(
        (row) => _operatorName(row.name).toLowerCase() == request.name.toLowerCase(),
      ).toList();
      if (existing.length > 1) throw const OperatorAlreadyConfigured();
      if (existing.isEmpty) {
        await OperatorTariffService(database).createInitialConfiguration(
          operatorId: 'OP-${request.id}',
          operatorName: request.name,
          tariffId: request.id,
          unitPriceMinor: request.deliveryMinor,
          pickupUnitPriceMinor: request.pickupMinor,
          pricesIncludeVat: request.pricesIncludeVat,
          currency: 'EUR',
          validFrom: request.validFrom,
          createdAt: request.validFrom,
        );
        if (request.validUntil != null) {
          await (database.update(database.operatorTariffs)
                ..where((row) => row.id.equals(request.id)))
              .write(OperatorTariffsCompanion(
                validUntil: Value(request.validUntil),
              ));
        }
        return;
      }
      final operator = existing.single;
      final tariffs = await (database.select(database.operatorTariffs)
            ..where((row) => row.operatorId.equals(operator.id)))
          .get();
      // A later contract must not extend an expired contract across the gap.
      // An active or future contract requires deliberate editing in Settings.
      if (tariffs.any((rate) =>
          rate.isActive && (rate.validUntil == null ||
              rate.validUntil!.isAfter(request.validFrom)))) {
        throw const OperatorAlreadyConfigured();
      }
      // A removed operator comes back when the rider adds it again.
      if (!operator.isActive) {
        await (database.update(database.logisticsOperators)
              ..where((row) => row.id.equals(operator.id)))
            .write(const LogisticsOperatorsCompanion(isActive: Value(true)));
      }
      final version = tariffs.fold<int>(
        0, (highest, rate) => rate.version > highest ? rate.version : highest,
      ) + 1;
      await database.into(database.operatorTariffs).insert(
        OperatorTariffsCompanion.insert(
          id: request.id,
          operatorId: operator.id,
          version: version,
          unitPriceMinor: request.deliveryMinor,
          pickupUnitPriceMinor: Value(request.pickupMinor),
          currency: 'EUR',
          validFrom: request.validFrom,
          validUntil: Value(request.validUntil),
          createdAt: request.validFrom,
          pricesIncludeVat: Value(request.pricesIncludeVat),
        ),
      );
    });
  }
}
