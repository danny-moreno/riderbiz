/// Carriers of the single operators list (tool/operators/operadoras_espana.json),
/// in list order. Shippers, platforms, historical names and networks that
/// deliver in Spain through another operator (Cainiao, DPD, Mondial Relay,
/// TNT) are excluded:
/// RiderBiz works only with last-mile operators. A test keeps this list in sync.
const spanishCarrierNames = [
  'DHL Express',
  'DHL Parcel',
  'FedEx Express',
  'UPS',
  'Correos',
  'Correos Express',
  'CTT Express',
  'GLS',
  'MRW',
  'NACEX',
  'Ontime',
  'SEUR',
  'TIPSA',
  'Amazon Road Transport',
  'Ara Vinc',
  'Citibox / Celeritas',
  'Citylogin',
  'InPost Spain',
  'Instapack',
  'Paack',
  'Akropost',
  'Asendia',
  'Hispapost',
  'Spring GDS',
  'Zeleris',
  'Envialia',
  'Ecoscooting',
  'Koiki',
  'Revoolt',
  'Shargo',
  'Method Advanced Logistics',
  'Délcom',
  'Mensos',
  'Mensakas',
  'Eraman',
  'Ziclo-P / CicloLab',
  'Txita',
  'e-log',
  'Balearic Supply Chain Solutions',
  'Atlax Logistics',
  'Tamdis',
  'Boyacá',
  'ADER',
  'Redur',
  'Logiexpress',
  'Logistics Express',
];

String _plain(String s) => s.toUpperCase()
    .replaceAll(RegExp('[ÁÀÂÄ]'), 'A').replaceAll(RegExp('[ÉÈÊË]'), 'E')
    .replaceAll(RegExp('[ÍÌÎÏ]'), 'I').replaceAll(RegExp('[ÓÒÔÖ]'), 'O')
    .replaceAll(RegExp('[ÚÙÛÜ]'), 'U').replaceAll('Ñ', 'N').trim();

/// Carriers whose name starts with [typed] first, then those with another
/// word starting with it (case and accents ignored). Nothing when empty or
/// when the text already is a listed carrier.
List<String> carrierSuggestions(String typed, {int limit = 4}) {
  final t = _plain(typed);
  if (t.isEmpty || spanishCarrierNames.any((n) => _plain(n) == t)) return const [];
  final starts = spanishCarrierNames.where((n) => _plain(n).startsWith(t));
  final words = spanishCarrierNames.where((n) => !_plain(n).startsWith(t) &&
      _plain(n).split(RegExp(r'[\s/.-]+')).any((w) => w.startsWith(t)));
  return [...starts, ...words].take(limit).toList();
}
