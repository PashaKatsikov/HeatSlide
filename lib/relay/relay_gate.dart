import 'dart:convert';

import 'config.dart';
import 'forge_client.dart';
import 'magma_vault.dart';
import 'relay_reply.dart';

// ============================================================
// RelayGate — POSTs the attribution body, reads the verdict
// ============================================================
// Sends the merged body to the gate endpoint. On an "allowed" reply the
// destination URL + expiry are cached so a returning launch can fall
// back to the cached URL if the network later fails. Missing endpoint
// or any error yields a rejection, which routes the user into the
// native game (never a blank screen).
// ============================================================

class RelayGate {
  RelayGate(this._vault);

  final MagmaVault _vault;

  Future<RelayReply> query(Map<String, dynamic> body) async {
    final String endpoint = SessionConfig.gateUrl;
    if (endpoint.isEmpty) {
      return RelayReply.rejected('no-endpoint');
    }

    try {
      final response = await forgeClient
          .post(
            Uri.parse(endpoint),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        return RelayReply.rejected('http-${response.statusCode}');
      }

      final Map<String, dynamic> map =
          jsonDecode(response.body) as Map<String, dynamic>;
      final RelayReply reply = RelayReply.fromMap(map);

      if (reply.allowed && reply.hasDestination) {
        await _vault.writePortalLink(reply.destination!);
        if (reply.staleAt != null) {
          await _vault.writePortalStaleAt(reply.staleAt!);
        }
      }
      return reply;
    } catch (e) {
      return RelayReply.rejected(e.toString());
    }
  }

  Future<String?> cachedLink() => _vault.readPortalLink();
}
