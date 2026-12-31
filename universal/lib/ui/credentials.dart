import 'package:flutter/material.dart';
import '../core/engine/openvpn_adapter.dart';

Future<Credentials?> promptCredentials(
  BuildContext context,
  bool user,
  bool key, {
  bool ipsec = false,
  bool ikev2 = false,
}) async {
  final fields = List.generate(3, (_) => TextEditingController());
  try {
    Widget entry(int i, String label) => TextField(
      controller: fields[i],
      obscureText: i != 0,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      decoration: InputDecoration(labelText: label),
    );
    return await showDialog<Credentials>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ikev2 ? 'IKEv2 / EAP' : ipsec ? 'L2TP / IPsec' : 'OpenVPN'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (user) entry(0, 'Username'),
              if (user) entry(1, 'Password'),
              if (ikev2) const Text('The system stores VPN credentials for this connection. Use a server with a trusted certificate.'),
              if (key) entry(2, ipsec ? 'IPsec pre-shared key' : 'Private key password'),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ListenableBuilder(
            listenable: Listenable.merge(fields),
            builder: (_, _) => FilledButton(
              onPressed:
                  (user && (fields[0].text.trim().isEmpty || fields[1].text.isEmpty)) ||
                      (key && fields[2].text.isEmpty)
                  ? null
                  : () => Navigator.pop(ctx, (
                      username: fields[0].text.trim(),
                      password: fields[1].text,
                      keyPassword: fields[2].text,
                    )),
              child: const Text('Connect'),
            ),
          ),
        ],
      ),
    );
  } finally {
    for (final field in fields) {
      field.dispose();
    }
  }
}
