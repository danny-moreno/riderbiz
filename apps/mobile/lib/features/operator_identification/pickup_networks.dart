/// RB-PUNTO-001 (approved by Danny, 02/12/2026): the pickup-point network of
/// each last-mile operator, with the name the operator gives it. Only the
/// network name: RiderBiz never stores point locations (no official source
/// licenses them). Kept in sync with `pickupNetwork` in the single operators
/// list (tool/operators/operadoras_espana.json) by a test.
class PickupNetwork {
  const PickupNetwork(this.id, this.name, this.button);

  /// Network id: one per network, shared by DHL Express and DHL Parcel.
  final String id;

  /// Full name, shown on the operator switch: «Entrego en `<name>`».
  final String name;

  /// Short name, shown on the button of the pending-package card.
  final String button;

  String get switchLabel => 'Entrego en $name';
}

/// Operator entry id of the single list → its network.
const pickupNetworksByCarrier = <String, PickupNetwork>{
  'dhl_express': _dhl,
  'dhl_parcel': _dhl,
  'ups': PickupNetwork('ups', 'UPS Access Point', 'Access Point'),
  'correos': PickupNetwork('correos', 'Oficinas de Correos y CityPaq', 'Oficina o CityPaq'),
  'correos_express': PickupNetwork('correos_express', 'Paq Punto', 'Paq Punto'),
  'ctt_express': PickupNetwork('ctt_express', 'Collectt Express', 'Collectt'),
  'gls': PickupNetwork('gls', 'GLS ParcelShop y Parcel Locker', 'ParcelShop'),
  'nacex': PickupNetwork('nacex', 'NACEX.shop', 'NACEX.shop'),
  'seur': PickupNetwork('seur', 'SEUR Pickup', 'SEUR Pickup'),
  'citibox': PickupNetwork('citibox', 'Punto Celeritas', 'Punto Celeritas'),
  'inpost': PickupNetwork('inpost', 'InPost Punto Pack y Lockers', 'Punto Pack o Locker'),
};
const _dhl = PickupNetwork('dhl', 'DHL ServicePoint', 'ServicePoint');

String _plain(String s) => s.toUpperCase()
    .replaceAll(RegExp('[ÁÀÂÄ]'), 'A').replaceAll(RegExp('[ÉÈÊË]'), 'E')
    .replaceAll(RegExp('[ÍÌÎÏ]'), 'I').replaceAll(RegExp('[ÓÒÔÖ]'), 'O')
    .replaceAll(RegExp('[ÚÙÛÜ]'), 'U').replaceAll('Ñ', 'N')
    .replaceAll(RegExp(r'\s+'), ' ').trim();

/// Operator names as riders write them (the single list, the onboarding list
/// and the printed brand). A network read through another operator
/// (DPD → SEUR, Mondial Relay → InPost) takes that operator's network.
const _names = <String, String>{
  'DHL': 'dhl_parcel',
  'DHL EXPRESS': 'dhl_express',
  'DHL PARCEL': 'dhl_parcel',
  'DHL ECOMMERCE': 'dhl_parcel',
  'UPS': 'ups',
  'CORREOS': 'correos',
  'CORREOS EXPRESS': 'correos_express',
  'CTT': 'ctt_express',
  'CTT EXPRESS': 'ctt_express',
  'GLS': 'gls',
  'NACEX': 'nacex',
  'SEUR': 'seur',
  'DPD': 'seur',
  'CITIBOX / CELERITAS': 'citibox',
  'CELERITAS': 'citibox',
  'CITIBOX': 'citibox',
  'INPOST': 'inpost',
  'INPOST SPAIN': 'inpost',
  'MONDIAL RELAY': 'inpost',
};

/// The network of an operator name («GLS», «InPost Spain», «GLS
/// (Logisfashion)»), or null when the operator has none in the list.
PickupNetwork? pickupNetworkFor(String? operatorName) {
  if (operatorName == null) return null;
  // «GLS (Logisfashion)»: the last-mile operator is the part before the origin.
  // «GLS · prueba»: the operators of the simulated workday (RB-SIM-001) are
  // the real ones with a suffix; without it the network never showed there
  // (Danny, 05-12-2026).
  final name = _plain(operatorName.split('(').first.split(' · vía ').first
      .replaceFirst(RegExp(r'\s*·\s*prueba\s*$', caseSensitive: false), ''));
  final id = _names[name];
  return id == null ? null : pickupNetworksByCarrier[id];
}
