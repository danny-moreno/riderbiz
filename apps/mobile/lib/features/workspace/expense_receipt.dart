class ExpenseReceipt {
  const ExpenseReceipt({required this.fileId, required this.name, required this.bytes,
    required this.pages, required this.sha256});
  final String fileId, name, sha256;
  final int bytes, pages;
  Map<String, Object> toJson() => {'fileId': fileId, 'name': name,
    'bytes': bytes, 'pages': pages, 'sha256': sha256};
  factory ExpenseReceipt.fromJson(Map<String, dynamic> data) {
    final id = data['fileId'] as String;
    final hash = data['sha256'] as String;
    final bytes = data['bytes'] as int, pages = data['pages'] as int;
    if (!RegExp(r'^(receipt|report)-[a-f0-9-]{36}\.pdf$').hasMatch(id) ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(hash) || bytes <= 0 || pages < 1 || pages > 200) {
      throw const FormatException('Invalid PDF receipt');
    }
    return ExpenseReceipt(fileId: id, name: data['name'] as String,
      bytes: bytes, pages: pages, sha256: hash);
  }
}
