import 'package:drift/drift.dart';

import '../../data/local/riderbiz_database.dart';

class OperatorTariffService {
  OperatorTariffService(this.database);

  final RiderBizDatabase database;

  Future<void> createInitialConfiguration({
    required String operatorId,
    required String operatorName,
    required String tariffId,
    required int unitPriceMinor,
    required String currency,
    required DateTime validFrom,
    int? pickupUnitPriceMinor,
    bool pricesIncludeVat = false,
    DateTime? createdAt,
  }) async {
    final normalizedOperatorId = operatorId.trim();
    final normalizedName = operatorName.trim();
    final normalizedTariffId = tariffId.trim();
    final normalizedCurrency = currency.trim().toUpperCase();

    if (normalizedOperatorId.isEmpty) {
      throw ArgumentError.value(operatorId, 'operatorId');
    }
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(operatorName, 'operatorName');
    }
    if (normalizedTariffId.isEmpty) {
      throw ArgumentError.value(tariffId, 'tariffId');
    }
    if (unitPriceMinor <= 0) {
      throw ArgumentError.value(unitPriceMinor, 'unitPriceMinor');
    }
    if (pickupUnitPriceMinor != null && pickupUnitPriceMinor < 0) {
      throw ArgumentError.value(pickupUnitPriceMinor, 'pickupUnitPriceMinor');
    }
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(normalizedCurrency)) {
      throw ArgumentError.value(currency, 'currency');
    }

    final timestamp = createdAt?.toUtc() ?? DateTime.now().toUtc();

    await database.transaction(() async {
      await database
          .into(database.logisticsOperators)
          .insert(
            LogisticsOperatorsCompanion.insert(
              id: normalizedOperatorId,
              name: normalizedName,
              createdAt: timestamp,
            ),
          );

      await database
          .into(database.operatorTariffs)
          .insert(
            OperatorTariffsCompanion.insert(
              id: normalizedTariffId,
              operatorId: normalizedOperatorId,
              version: 1,
              unitPriceMinor: unitPriceMinor,
              pickupUnitPriceMinor: Value(pickupUnitPriceMinor),
              currency: normalizedCurrency,
              validFrom: validFrom.toUtc(),
              createdAt: timestamp,
              pricesIncludeVat: Value(pricesIncludeVat),
            ),
          );
    });
  }

  Future<bool> hasActiveConfiguration({DateTime? at}) async {
    final moment = at?.toUtc() ?? DateTime.now().toUtc();
    final operators = database.logisticsOperators;
    final tariffs = database.operatorTariffs;

    final query =
        database.select(tariffs).join([
          innerJoin(operators, operators.id.equalsExp(tariffs.operatorId)),
        ])..where(
          operators.isActive.equals(true) &
              tariffs.isActive.equals(true) &
              tariffs.validFrom.isSmallerOrEqualValue(moment) &
              (tariffs.validUntil.isNull() |
                  tariffs.validUntil.isBiggerThanValue(moment)),
        );

    return (await query.get()).isNotEmpty;
  }

  Future<OperatorTariff> createTariffVersion({
    required String operatorId,
    required String tariffId,
    required int unitPriceMinor,
    required String currency,
    required DateTime validFrom,
    int? pickupUnitPriceMinor,
    bool clearPickupPrice = false,
    /// Null keeps what the previous version said («Sin IVA» for the first).
    bool? pricesIncludeVat,
    DateTime? createdAt,
  }) async {
    final normalizedOperatorId = operatorId.trim();
    final normalizedTariffId = tariffId.trim();
    final normalizedCurrency = currency.trim().toUpperCase();
    final effectiveFrom = validFrom.toUtc();

    if (normalizedOperatorId.isEmpty) {
      throw ArgumentError.value(operatorId, 'operatorId');
    }
    if (normalizedTariffId.isEmpty) {
      throw ArgumentError.value(tariffId, 'tariffId');
    }
    if (unitPriceMinor <= 0) {
      throw ArgumentError.value(unitPriceMinor, 'unitPriceMinor');
    }
    if (pickupUnitPriceMinor != null && pickupUnitPriceMinor < 0) {
      throw ArgumentError.value(pickupUnitPriceMinor, 'pickupUnitPriceMinor');
    }
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(normalizedCurrency)) {
      throw ArgumentError.value(currency, 'currency');
    }

    final timestamp = createdAt?.toUtc() ?? DateTime.now().toUtc();

    return database.transaction<OperatorTariff>(() async {
      final operator = await (database.select(
        database.logisticsOperators,
      )..where((row) => row.id.equals(normalizedOperatorId))).getSingleOrNull();

      if (operator == null || !operator.isActive) {
        throw StateError('Active logistics operator not found');
      }

      final previousTariffs =
          await (database.select(database.operatorTariffs)
                ..where(
                  (tariff) => tariff.operatorId.equals(normalizedOperatorId),
                )
                ..orderBy([(tariff) => OrderingTerm.desc(tariff.version)]))
              .get();

      // An operator added without a rate («Tarifa pendiente») gets its first
      // version here; amounts already recorded are never recalculated.
      if (previousTariffs.isEmpty) {
        await database.into(database.operatorTariffs).insert(OperatorTariffsCompanion.insert(
          id: normalizedTariffId, operatorId: normalizedOperatorId, version: 1,
          unitPriceMinor: unitPriceMinor, pickupUnitPriceMinor: Value(clearPickupPrice ? null : pickupUnitPriceMinor),
          currency: normalizedCurrency, validFrom: effectiveFrom, createdAt: timestamp,
          pricesIncludeVat: Value(pricesIncludeVat ?? false)));
        return (await (database.select(database.operatorTariffs)
              ..where((t) => t.id.equals(normalizedTariffId))).getSingle());
      }

      final previousTariff = previousTariffs.first;

      if (!effectiveFrom.isAfter(previousTariff.validFrom)) {
        throw StateError('New tariff must start after the previous tariff');
      }

      await (database.update(database.operatorTariffs)
            ..where((tariff) => tariff.id.equals(previousTariff.id)))
          .write(OperatorTariffsCompanion(validUntil: Value(effectiveFrom)));

      await database
          .into(database.operatorTariffs)
          .insert(
            OperatorTariffsCompanion.insert(
              id: normalizedTariffId,
              operatorId: normalizedOperatorId,
              version: previousTariff.version + 1,
              unitPriceMinor: unitPriceMinor,
              pickupUnitPriceMinor: Value(
                clearPickupPrice
                    ? null
                    : pickupUnitPriceMinor ??
                          previousTariff.pickupUnitPriceMinor,
              ),
              currency: normalizedCurrency,
              validFrom: effectiveFrom,
              createdAt: timestamp,
              pricesIncludeVat: Value(
                pricesIncludeVat ?? previousTariff.pricesIncludeVat,
              ),
            ),
          );

      return (database.select(
        database.operatorTariffs,
      )..where((tariff) => tariff.id.equals(normalizedTariffId))).getSingle();
    });
  }

  Future<List<OperatorTariff>> activeTariffsForOperator({
    required String operatorId,
    DateTime? at,
  }) {
    final moment = at?.toUtc() ?? DateTime.now().toUtc();

    return (database.select(database.operatorTariffs)
          ..where(
            (tariff) =>
                tariff.operatorId.equals(operatorId) &
                tariff.isActive.equals(true) &
                tariff.validFrom.isSmallerOrEqualValue(moment) &
                (tariff.validUntil.isNull() |
                    tariff.validUntil.isBiggerThanValue(moment)),
          )
          ..orderBy([(tariff) => OrderingTerm.desc(tariff.version)]))
        .get();
  }

  /// Removes an operator from the list (Danny, 05-12-2026) without touching
  /// recorded amounts: the operator is deactivated and its open tariffs end
  /// now. Tariff rows stay for the accounting records.
  Future<void> retireOperator(String operatorId, {required DateTime at}) =>
      database.transaction(() async {
        final moment = at.toUtc();
        await (database.update(database.logisticsOperators)
              ..where((row) => row.id.equals(operatorId)))
            .write(const LogisticsOperatorsCompanion(isActive: Value(false)));
        await (database.update(database.operatorTariffs)
              ..where((row) => row.operatorId.equals(operatorId) &
                  (row.validUntil.isNull() | row.validUntil.isBiggerThanValue(moment))))
            .write(OperatorTariffsCompanion(validUntil: Value(moment)));
      });
}
