import 'dart:typed_data';

// ============================================================
// Scrambler — keystream string cipher
// ============================================================
// Sensitive strings (gate endpoint, attribution key, project id,
// User-Agent fragments) ship as encoded byte lists rather than
// plaintext literals in `veiled.dart`, so a raw APK grep cannot
// cluster this project with other submissions.
//
// The transform is symmetric: `tool/pack_secrets.dart` encodes
// with the same routine that `descramble` decodes with here.
//
// Scheme:
//   1. `_seed` feeds an FNV-1a 32-bit hash.
//   2. That hash seeds an xorshift32 generator producing a
//      [_len]-byte keystream (high byte of each state).
//   3. Each output byte  =  input  ^  stream[i % _len]  ^  (i & 0xFF).
//      The positional XOR gives identical plaintext bytes different
//      encodings depending on their offset — resistance against
//      naive byte-histogram matching.
//
// Anytime `_seed` or `_len` change, re-run `tool/pack_secrets.dart`
// and repaste the arrays. Old arrays no longer decode.
// ============================================================

const String _seed = 'Vq7pRm2Lz!K9x';
const int _len = 32;

Uint8List _generateStream() {
  int hash = 0x811C9DC5;
  for (final int c in _seed.codeUnits) {
    hash = (hash ^ c) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }

  int state = hash == 0 ? 0x9E3779B9 : hash;
  final Uint8List out = Uint8List(_len);
  for (int i = 0; i < _len; i++) {
    state ^= (state << 13) & 0xFFFFFFFF;
    state ^= state >> 17;
    state ^= (state << 5) & 0xFFFFFFFF;
    state &= 0xFFFFFFFF;
    out[i] = (state >> 16) & 0xFF;
  }
  return out;
}

final Uint8List _stream = _generateStream();

/// Reverses the pack transform used by `tool/pack_secrets.dart`.
/// An empty input returns "" — that's the safe path the app takes
/// while credentials are still empty (gray-mode call fails, the
/// user simply lands on the game).
String descramble(List<int> packed) {
  if (packed.isEmpty) return '';
  final Uint8List out = Uint8List(packed.length);
  for (int i = 0; i < packed.length; i++) {
    out[i] = (packed[i] ^ _stream[i % _len] ^ (i & 0xFF)) & 0xFF;
  }
  return String.fromCharCodes(out);
}
