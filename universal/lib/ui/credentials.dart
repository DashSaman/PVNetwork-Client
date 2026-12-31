import 'package:flutter/material.dart';
import '../core/engine/openvpn_adapter.dart';
import 'page_frame.dart';

Future<Credentials?> promptCredentials(
  BuildContext context,
  bool user,
  bool key, {
  bool ipsec = false,
  bool ikev2 = false,
  bool sstp = false,
}) async {
  final fields = List<String>.filled(3, '');
  String t(String en, String fa) => labelFor(context, en, fa);
  return showDialog<Credentials>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        Widget entry(int i, String label) => TextField(
          textDirection: TextDirection.ltr,
          onChanged: (text) => update(() => fields[i] = text),
          obscureText: i != 0,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          decoration: InputDecoration(labelText: label),
        );
        return AlertDialog(
          scrollable: true,
          title: Text(
            ikev2
                ? 'IKEv2 / EAP'
                : ipsec
                ? 'L2TP / IPsec'
                : sstp
                ? 'SSTP / PPP'
                : 'OpenVPN',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (user) entry(0, t('Username', 'نام کاربری')),
                if (user) const SizedBox(height: 14),
                if (user) entry(1, t('Password', 'گذرواژه')),
                if (ikev2)
                  Text(
                    t(
                      'The system stores VPN credentials for this connection. Use a server with a trusted certificate.',
                      'سیستم اطلاعات ورود را برای این اتصال نگه می‌دارد. از سروری با گواهی معتبر استفاده کنید.',
                    ),
                  ),
                if (key && user) const SizedBox(height: 14),
                if (key)
                  entry(
                    2,
                    ipsec
                        ? t('IPsec pre-shared key', 'کلید مشترک IPsec')
                        : t('Private key password', 'رمز کلید خصوصی'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('Cancel', 'انصراف')),
            ),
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
              child: Text(t('Connect', 'اتصال')),
            ),
          ],
        );
      },
    ),
  );
}
