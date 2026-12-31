import 'package:flutter/material.dart';
import '../controller.dart';
import '../core/engine/custom_routes.dart';
import 'page_frame.dart';

Future<void> editRoutes(BuildContext context, PVController controller) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => RouteEditor(controller: controller)),
    );

class RouteEditor extends StatefulWidget {
  const RouteEditor({super.key, required this.controller});
  final PVController controller;
  @override
  State<RouteEditor> createState() => _RouteEditorState();
}

class _RouteEditorState extends State<RouteEditor> {
  final input = TextEditingController();
  bool direct = false, saving = false;
  String? error;
  String t(String en, String fa) => labelFor(context, en, fa);
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> change({UserRoute? remove}) async {
    if (saving) return;
    final entries = [...widget.controller.routes];
    if (remove != null) {
      entries.remove(remove);
    } else {
      try {
        final rule = UserRoute.parse(input.text, direct: direct);
        if (entries.any((r) => r.target == rule.target)) {
          setState(
            () => error = t(
              'This entry already exists.',
              'این مسیر از قبل وجود دارد.',
            ),
          );
          return;
        }
        if (entries.length >= UserRoute.limit) {
          setState(
            () =>
                error = t('Maximum 256 entries.', 'حداکثر ۲۵۶ مسیر مجاز است.'),
          );
          return;
        }
        entries.insert(0, rule);
      } on FormatException {
        setState(
          () => error = t(
            'Enter a domain, IP or network in CIDR format.',
            'دامنه، IP یا محدودهٔ شبکه با فرمت CIDR وارد کنید.',
          ),
        );
        return;
      }
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.controller.saveRoutes(entries);
      if (!mounted) return;
      if (remove == null) input.clear();
      FocusScope.of(context).unfocus();
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'Could not save this setting.',
            'ذخیرهٔ تنظیمات انجام نشد.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final via = t('Through VPN', 'از طریق VPN');
    final bypass = t('Direct', 'مستقیم');
    final rules = widget.controller.routes;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t('Custom routes', 'مسیرهای دلخواه'))),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                Text(
                  t(
                    'Applies on the next Xray connection, except WireGuard. VPN rules take priority. Direct sites see your real IP.',
                    'از اتصال بعدی Xray به‌جز وایرگارد اعمال می‌شود. مسیر VPN اولویت دارد. مقصدهای مستقیم IP واقعی شما را می‌بینند.',
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  key: const ValueKey('route-input'),
                  controller: input,
                  enabled: !saving,
                  autocorrect: false,
                  enableSuggestions: false,
                  enableIMEPersonalizedLearning: false,
                  keyboardType: TextInputType.url,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: t('IP address or domain', 'آی‌پی یا دامنه'),
                    hintText: 'example.org',
                    helperText: 'example.org  ·  192.0.2.1  ·  2001:db8::/32',
                    helperMaxLines: 3,
                    errorText: error,
                    errorMaxLines: 4,
                  ),
                  onChanged: (_) {
                    if (error != null) setState(() => error = null);
                  },
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    for (final option in [false, true])
                      ChoiceChip(
                        key: ValueKey('route-mode-$option'),
                        label: Text(option ? bypass : via),
                        selected: option == direct,
                        onSelected: saving
                            ? null
                            : (_) => setState(() => direct = option),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const ValueKey('add-route'),
                  icon: const Icon(Icons.add),
                  onPressed: saving ? null : () => change(),
                  label: Text(t('Add route', 'افزودن مسیر')),
                ),
                const SizedBox(height: 20),
                if (rules.isNotEmpty)
                  Text(
                    t('Saved routes', 'مسیرهای ذخیره‌شده'),
                    style: theme.textTheme.titleMedium,
                  ),
                for (final rule in rules)
                  ListTile(
                    key: ValueKey('route-${rule.target}'),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      rule.direct
                          ? Icons.public_rounded
                          : Icons.shield_outlined,
                    ),
                    title: Text(rule.target, textDirection: TextDirection.ltr),
                    subtitle: Text(rule.direct ? bypass : via),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: '${t('Delete', 'حذف')} ${rule.target}',
                      onPressed: saving ? null : () => change(remove: rule),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
