/// Which experience the shell locked onto for this install.
///
/// - [portal]  → the returning user was routed into the WebView on their
///               last successful gate reply. Priority path.
/// - [native]  → the gate denied on first install. This is permanent for
///               the install; we never re-ask the gate again.
/// - [unknown] → first launch, no decision recorded yet.
enum RouteMode {
  portal,
  native,
  unknown;

  static RouteMode decode(String? raw) {
    switch (raw) {
      case 'portal':
        return RouteMode.portal;
      case 'native':
        return RouteMode.native;
      default:
        return RouteMode.unknown;
    }
  }

  String encode() => name;
}
