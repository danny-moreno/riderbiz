import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';

import '../../generated_migrations/schema.dart';
import '../../generated_migrations/schema_v5.dart' as v5;

void main() {
  test(
    'v5 to v6 preserves existing tariff and leaves unknown pickup unconfigured',
    () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final schema = await verifier.schemaAt(5);
      final old = v5.DatabaseAtV5(schema.newConnection());
      await old.customStatement(
        "INSERT INTO logistics_operators (id,name,created_at) VALUES ('op','DHL',1)",
      );
      await old.customStatement(
        "INSERT INTO operator_tariffs (id,operator_id,version,unit_price_minor,currency,valid_from,created_at) VALUES ('t','op',1,125,'EUR',1,1)",
      );
      await old.close();
      final db = RiderBizDatabase.forTesting(schema.newConnection());
      try {
        await verifier.migrateAndValidate(db, 7);
        final rate = await db.select(db.operatorTariffs).getSingle();
        expect(rate.unitPriceMinor, 125);
        expect(rate.pickupUnitPriceMinor, isNull);
        expect(rate.currency, 'EUR');
      } finally {
        await db.close();
      }
    },
  );
}
