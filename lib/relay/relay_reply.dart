/// Parsed reply from the gate (config) endpoint.
///
/// Wire format from the backend is `{ ok, url, expires, message }`. Field
/// names are renamed inside the app but JSON keys map verbatim so the
/// backend contract is preserved.
class RelayReply {
  const RelayReply({
    required this.allowed,
    this.destination,
    this.note,
    this.staleAt,
  });

  /// Backend `ok` — true means load [destination] in the WebView.
  final bool allowed;

  /// Backend `url` — the content URL to display.
  final String? destination;

  /// Backend `message` — diagnostic label (e.g. "organic").
  final String? note;

  /// Backend `expires` — Unix seconds after which [destination] should
  /// be refreshed with a new gate call.
  final int? staleAt;

  factory RelayReply.fromMap(Map<String, dynamic> map) {
    return RelayReply(
      allowed: map['ok'] as bool? ?? false,
      destination: map['url'] as String?,
      note: map['message'] as String?,
      staleAt: map['expires'] as int?,
    );
  }

  factory RelayReply.rejected(String note) =>
      RelayReply(allowed: false, note: note);

  bool get hasDestination =>
      destination != null && destination!.isNotEmpty;
}
