// ignore_for_file: avoid_print
// ============================================================
// Heat Slide — secret packer
// ============================================================
// Emits keystream-encoded byte arrays for the sensitive strings
// consumed by lib/relay/veiled.dart. Run once, then paste the
// arrays into that file.
//
// Usage:
//   dart run tool/pack_secrets.dart
//
// Always run with `dart run`, never PowerShell — PowerShell wraps
// ints to 32 bits and produces the wrong bytes.
// ============================================================

const String _seed = 'Vq7pRm2Lz!K9x';
const int _len = 32;

List<int> _stream() {
  int h = 0x811C9DC5;
  for (final int c in _seed.codeUnits) {
    h = (h ^ c) & 0xFFFFFFFF;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  int s = h == 0 ? 0x9E3779B9 : h;
  final List<int> out = List<int>.filled(_len, 0);
  for (int i = 0; i < _len; i++) {
    s ^= (s << 13) & 0xFFFFFFFF;
    s ^= s >> 17;
    s ^= (s << 5) & 0xFFFFFFFF;
    s &= 0xFFFFFFFF;
    out[i] = (s >> 16) & 0xFF;
  }
  return out;
}

final List<int> _st = _stream();

List<int> _pack(String v) {
  final List<int> input = v.codeUnits;
  final List<int> out = List<int>.filled(input.length, 0);
  for (int i = 0; i < input.length; i++) {
    out[i] = (input[i] ^ _st[i % _len] ^ (i & 0xFF)) & 0xFF;
  }
  return out;
}

void _emit(String label, String text) {
  if (text.isEmpty) {
    print('// $label — empty');
    print('const <int>[];\n');
    return;
  }
  final List<int> bytes = _pack(text);
  print('// $label  <= "$text"');
  print('const <int>[${bytes.join(', ')}],\n');
}

void main() {
  // The gate (config) endpoint the WebView-decision request is POSTed to.
  const String gateEndpoint = 'https://heatsllide.com/config.php';

  // AppsFlyer GCD (organic-retry) prefix. Full URL is assembled at runtime.
  const String gcdPrefix = 'https://gcdsdk.appsflyer.com/install_data/v4.0/';

  // Forged Chrome / WebKit tokens for the User-Agent string.
  // Chrome major stays at 149; build/patch are unique to HeatSlide.
  const String chromeVer = '149.0.7684.113';
  const String webkitVer = '537.36';

  // Credentials supplied by the manager.
  const String attributionKey = 'trYUjQjgpCuUEqkmjDRNoL';
  const String messagingProject = '478395993867';

  print('=== Heat Slide veiled-string packer ===\n');
  _emit('gate endpoint', gateEndpoint);
  _emit('gcd prefix', gcdPrefix);
  _emit('chrome version', chromeVer);
  _emit('webkit version', webkitVer);
  _emit('attribution key', attributionKey);
  _emit('messaging project', messagingProject);
}
