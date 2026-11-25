import '../label_ocr/ocr_text_observation.dart';
import '../operator_identification/visual_logo_detector.dart';
import 'dhl_connect_address_guide.dart';
import 'label_model.dart';

class DhlConnectZoneRead {
  const DhlConnectZoneRead({
    this.address,
    this.operatorText = '',
    this.authorized = false,
  });
  final OcrTextObservation? address;
  final String operatorText;
  final bool authorized;
}

/// This reader has no full-frame OCR port. Its only OCR inputs are the operator
/// header when necessary and the interior of the four recipient corners.
abstract final class DhlConnectZoneReader {
  static LabelRegion? headerRegion(LabelRegion recipient) {
    if (!recipient.valid) return null;
    final left = (recipient.x - recipient.width * .02).clamp(0.0, 1.0);
    final right = (recipient.right + recipient.width * .06).clamp(0.0, 1.0);
    final top = (recipient.y - recipient.height * 1.1).clamp(0.0, 1.0);
    final bottom = (recipient.y - recipient.height * .45).clamp(0.0, 1.0);
    final region = LabelRegion(left, top, right - left, bottom - top);
    return region.valid ? region : null;
  }

  static Future<DhlConnectZoneRead> read({
    required LabelRegion? geometry,
    required LabelRegion? stableRecipient,
    required VisualLogoScan visual,
    required Future<OcrTextObservation> Function(LabelRegion) recognizeRegion,
  }) async {
    if (geometry == null) return const DhlConnectZoneRead();
    var authorized = DhlConnectAddressGuide.eligible(visual);
    var operatorText = '';
    if (!authorized) {
      final header = headerRegion(geometry);
      if (header == null) return const DhlConnectZoneRead();
      final read = await recognizeRegion(header);
      authorized = DhlConnectAddressGuide.eligibleText(read.text, visual);
      // Retain only the operator authorized by this current header observation.
      // Sender details accidentally intersecting the header never enter fields.
      if (authorized) operatorText = 'DHL';
    }
    if (!authorized || stableRecipient == null) {
      return DhlConnectZoneRead(
        operatorText: operatorText,
        authorized: authorized,
      );
    }
    return DhlConnectZoneRead(
      address: await recognizeRegion(stableRecipient),
      operatorText: operatorText,
      authorized: true,
    );
  }
}
