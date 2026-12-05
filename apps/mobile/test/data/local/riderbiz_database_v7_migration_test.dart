import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';

import '../../generated_migrations/schema.dart';
import '../../generated_migrations/schema_v6.dart' as v6;

void main() {
  test('v6 to v7 keeps the tariff and takes its prices as «Sin IVA»', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final schema = await verifier.schemaAt(6);
    final old = v6.DatabaseAtV6(schema.newConnection());
    await old.customStatement(
      "INSERT INTO logistics_operators (id,name,created_at) VALUES ('op','NACEX',1)",
    );
    await old.customStatement(
      "INSERT INTO operator_tariffs (id,operator_id,version,unit_price_minor,pickup_unit_price_minor,currency,valid_from,created_at) VALUES ('t','op',1,125,90,'EUR',1,1)",
    );
    await old.close();
    final db = RiderBizDatabase.forTesting(schema.newConnection());
    try {
      await verifier.migrateAndValidate(db, 7);
      final rate = await db.select(db.operatorTariffs).getSingle();
      expect(rate.unitPriceMinor, 125);
      expect(rate.pickupUnitPriceMinor, 90);
      expect(rate.pricesIncludeVat, isFalse);
    } finally {
      await db.close();
    }
  });
}
