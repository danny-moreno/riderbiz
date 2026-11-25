// Experimental local reference index. Similarity is not carrier certainty.
import 'visual_logo_detector.dart';

const visualLogoCatalogVersion = 'RB-OP-VIS-20261030-v1';
const visualLogoCatalog = <VisualLogoTemplate>[
  VisualLogoTemplate(
    id: 'amazon_smile',
    brandId: 'amazon',
    aspect: 3.6558541150292223,
    minimumScore: 0.9,
    packedMask: 'wAAAAAAAAADgAAAAAAAAAPAAAAAAAADAeAAAAAAAA/h8AAAAAAAP/j4AAAAAAA//PwAAAAAAH/8fgAAAAAAI/w/gAAAAAAAPD/gAAAAAAA8H/AAAAAADHwP/gAAAAAeeAf/gAAAAH54A//wAAAB/HAB//8AAD/88AD//8Dz//jwAH//////4fAAP//////B4AAP/////4PAAAf////+AYAAAP////gAAAAAP///4AAAAAAD//+AAAAAAAAfwAAAA',
    source: 'https://assets.aboutamazon.com/2e/d7/ac71f1f344c39f8949f48fc89e71/amazon-logo-squid-ink-smile-orange.png',
    sourceKind: 'official_shape',
    featureHash:
        'dc8b76aad1154dae3ac6b2b2148afac64c51546185c808c30b323b79e4fde5f9',
  ),
  VisualLogoTemplate(
    id: 'dhl',
    brandId: 'dhl',
    aspect: 7.194734708645799,
    minimumScore: 0.9,
    packedMask: 'AB//g/P7+AAAP//D4/PwAAA//8Pj8/AAAD//x+Pn8AAAP//H4+fwAAB//8/H7+AAAH//z//v4AAAAA/P/8/gAAAAD9//78AAAA/P3//PwAAAD8/f/5+AAAAPj5//n4AAAB/P//8fgAAAH4+//5+AAAA/AAAAAAAAAD+AAD8//v//P/5+Pz/+//+//39/f/7//3/8fH5//P//f/7+fn/+/gB//Px8f/wA/v/8/v5////+//D8/D////9/+Pz+AAAA',
    source: 'https://www.dhl.com/content/dam/dhl/global/core/images/logos/dhl-logo.svg',
    sourceKind: 'official_shape',
    featureHash:
        '0d665e2489f2a6af586e0cbe04bdeedfeb32c95b60364e9de31c443230df8528',
  ),
  VisualLogoTemplate(
    id: 'dhl_core',
    brandId: 'dhl',
    aspect: 5.14512066050408,
    minimumScore: 0.86,
    packedMask: 'H//8B/h/n/A///wP8P+f4D///g/4/z/gP//+D/n/P+A///8P8f4/4H///x/h/n/Af///P+P8f4B///8///7/gAAA/z///P+AD/D+P//4/4AP+f9///H/AA/x/v//+f4AD/P8///7/gAf4fz///P+AD/x/GAAAAAAP//x/j/H//+///n+P+f//z//8/4/5//+f//z/D/P//7///P+f4///P//5/z/j//8///H/P+P/////w/w/4P/+///B/hgAAAA',
    source: 'https://www.dhl.com/content/dam/dhl/global/core/images/logos/dhl-logo.svg',
    sourceKind: 'official_shape_core',
    featureHash:
        '5f9d242b43d8caf92bc1bdc1ca5423c8f673061b510047aa237a2e459ba4fa26',
  ),
  VisualLogoTemplate(
    id: 'ctt_express_horizontal',
    brandId: 'ctt_express',
    aspect: 5.392477685377889,
    minimumScore: 0.9,
    packedMask: 'AEIAAAAAAAAAzgAAAAAAAADMAAAAAAAADO8ewvi3j588/x/i/P/PsHzvM2bs/sww/v8jJMTMaDD0/zE+xohIMODOMTzGjGw4wMxjPMaMbjzgzn8YxI/nnuDOfzzGjgOH4M5wPMaIA4fAzCA8xogAg+DOMDzMjACD8M8wds6OQYP8/zhn7I/Pv3zvH8L4g8++fvcfQ+AAAAAAAAAAwAAAAAAAAADAAAAAAAAAAMAAAAAAAAAAwAAAAAAAAABAAAAA',
    source: 'https://www.cttexpress.com/application/themes/images/logo_ctt_express.svg',
    sourceKind: 'official_shape',
    featureHash:
        '7dd351a6989a8445ef252d703aa1c115ba6caaafd013e1d03108c41211046f24',
  ),
  VisualLogoTemplate(
    id: 'ctt_express_observed',
    brandId: 'ctt_express',
    aspect: 1.2554965823129545,
    minimumScore: 0.83,
    packedMask: 'AAAAAA+AAAAAAAAB/4AH4AA/+AP/AH/gB///4/+Af+Af///j//h//H///8P/+P//f/wAB//4////4AAH/wD////gAAf+Af/A/8AAB/4A/8D/wAAH/gH/gH/gAA/+Af+Af/wAD/wB/4A///8H/AP/gA///4f/4//AA///B//h//wDB8QB/+D/+Af4AAADAD/4BwOecAAAAAAH8//9//HwQAcD44/vf//gB////Z/z78AAAA//j+f48AAAAwAAB8fg',
    source: 'EV-016 / reviewed logo-only ROI',
    sourceKind: 'evidence_logo_only_experimental',
    featureHash:
        'ba62376d0100cac92ae5db43e90755f6cd105505f23cdaa54a43b91db9fa1f58',
  ),
];
