/// Only an opaque, short-lived server ticket belongs in the QR.
/// Identity, organization, permissions and subscription come from the server.
class TeamJoinTicket {
  TeamJoinTicket({required this.token, required this.expiresAt}) {
    if (!RegExp(r'^[A-Za-z0-9_-]{32,128}$').hasMatch(token)) {
      throw const FormatException('Invalid team ticket');
    }
  }
  final String token;
  final DateTime expiresAt;
  String get qrValue => 'riderbiz://team/join?v=1&ticket=$token';

  static String parseQr(String value) {
    if (value.length > 256) throw const FormatException('QR demasiado largo');
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'riderbiz' ||
        uri.host != 'team' ||
        uri.path != '/join' ||
        uri.fragment.isNotEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        uri.queryParametersAll.length != 2 ||
        uri.queryParametersAll['v']?.length != 1 ||
        uri.queryParameters['v'] != '1' ||
        uri.queryParametersAll['ticket']?.length != 1) {
      throw const FormatException('QR de equipo no válido');
    }
    final token = uri.queryParameters['ticket'] ?? '';
    if (!RegExp(r'^[A-Za-z0-9_-]{32,128}$').hasMatch(token)) {
      throw const FormatException('QR de equipo no válido');
    }
    return token;
  }
}

class TeamJoinPreview {
  const TeamJoinPreview({
    required this.requestId,
    required this.workerName,
    required this.expiresAt,
  });
  final String requestId;
  final String workerName;
  final DateTime expiresAt;
}

/// Implement with authenticated sessions. Every operation is authorized server-side.
/// issue: basic worker; preview/confirm: owner of the target organization.
/// confirm must atomically consume the ticket, reject replay/expiry and must
/// never start a charge without a separate subscription authorization.
abstract interface class TeamPairingGateway {
  Future<TeamJoinTicket> issueWorkerTicket();
  Future<TeamJoinPreview> previewWorker(String opaqueToken);
  Future<void> confirmWorker(String requestId);
}
