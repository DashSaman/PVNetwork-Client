import 'package:flutter/material.dart';
import '../core/engine/openvpn_adapter.dart';

Future<Credentials?> promptCredentials(
  BuildContext context,
  bool user,
  bool key, {
  bool ipsec = false,
  bool ikev2 = false,
}) async {
  final fields = List<String>.filled(3, '');
  return showDialog<Credentials>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
      Widget entry(int i, String label) => TextField(
        onChanged: (text) => update(() => fields[i] = text),
        obscureText: i != 0,
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        decoration: InputDecoration(labelText: label),
      );
      return AlertDialog(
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
          FilledButton(
            onPressed:
                (user && (fields[0].trim().isEmpty || fields[1].isEmpty)) ||
                    (key && fields[2].isEmpty)
                ? null
                : () => Navigator.pop(ctx, (
                    username: fields[0].trim(),
                    password: fields[1],
                    keyPassword: fields[2],
                  )),
            child: const Text('Connect'),
          ),
        ],
      );
    }),
  );
}
