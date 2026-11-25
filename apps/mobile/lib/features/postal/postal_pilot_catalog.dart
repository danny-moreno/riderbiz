import 'postal_resolver.dart';

/// Reviewed association, not exhaustive postcode coverage or a national dataset.
/// Source checked 2026-10-30. No address, names or parcel data are distributed.
final riderbizPostalPilotCatalog = PostalCatalog(
  version: 'RB-POSTAL-ES-PILOT-20261030-v1',
  places: const [
    PostalPlace(
      id: 'es-navarra-villava-atarrabia',
      countryCode: 'ES',
      postalCode: '31610',
      locality: 'Villava/Atarrabia',
      municipality: 'Villava/Atarrabia',
      province: 'Navarra',
      aliases: ['Villava', 'Atarrabia', 'Villava Atarrabia'],
      provinceAliases: ['Nafarroa', 'Comunidad Foral de Navarra'],
      source: 'https://sedeelectronica.villava.es/default.aspx',
    ),
  ],
);
