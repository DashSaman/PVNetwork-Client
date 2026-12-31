import 'package:flutter/widgets.dart';

const languageNames = {
  'en': 'English',
  'fa': 'فارسی',
  'ar': 'العربية',
  'ru': 'Русский',
  'zh': '简体中文',
};
final appLocales = languageNames.keys.map(Locale.new).toList(growable: false);

String appLanguage(BuildContext context) {
  final language = Localizations.maybeLocaleOf(context)?.languageCode;
  if (language == 'en' && Directionality.of(context) == TextDirection.rtl) {
    return 'fa';
  }
  return languageNames.containsKey(language) ? language! : 'en';
}

String translated(String code, String en, String fa) {
  final entry = translations[en];
  return switch (code) {
    'fa' => fa,
    'ar' => entry?.ar ?? en,
    'ru' => entry?.ru ?? en,
    'zh' => entry?.zh ?? en,
    _ => en,
  };
}

// Keep the English fallback next to the original Persian at each call site.
const translations = <String, ({String ar, String ru, String zh})>{
  'Add a server': (ar: 'إضافة خادم', ru: 'Добавить сервер', zh: '添加服务器'),
  'Paste a link': (ar: 'لصق رابط', ru: 'Вставить ссылку', zh: '粘贴链接'),
  'Use the link you just copied': (
    ar: 'استخدم الرابط الذي نسخته للتو',
    ru: 'Использовать последнюю скопированную ссылку',
    zh: '使用刚复制的链接',
  ),
  'Choose a file': (ar: 'اختيار ملف', ru: 'Выбрать файл', zh: '选择文件'),
  'OpenVPN, WireGuard or a text file': (
    ar: 'ملف OpenVPN أو WireGuard أو ملف نصي',
    ru: 'OpenVPN, WireGuard или текстовый файл',
    zh: 'OpenVPN、WireGuard 或文本文件',
  ),
  'Subscription link': (
    ar: 'رابط الاشتراك',
    ru: 'Ссылка на подписку',
    zh: '订阅链接',
  ),
  'Preview servers before saving': (
    ar: 'راجع الخوادم قبل الحفظ',
    ru: 'Проверить серверы перед сохранением',
    zh: '保存前预览服务器',
  ),
  'Manual configuration': (
    ar: 'إعداد يدوي',
    ru: 'Ручная настройка',
    zh: '手动配置',
  ),
  'Type or paste full settings': (
    ar: 'أدخل الإعدادات كاملة أو الصقها',
    ru: 'Введите или вставьте все настройки',
    zh: '输入或粘贴完整配置',
  ),
  'Server address': (ar: 'عنوان الخادم', ru: 'Адрес сервера', zh: '服务器地址'),
  'Connection imported.': (
    ar: 'تمت إضافة الاتصال.',
    ru: 'Подключение добавлено.',
    zh: '已导入连接。',
  ),
  'File imported.': (
    ar: 'تم استيراد الملف.',
    ru: 'Файл импортирован.',
    zh: '已导入文件。',
  ),
  'Connection type': (ar: 'نوع الاتصال', ru: 'Тип подключения', zh: '连接类型'),
  'Server name or IP': (
    ar: 'اسم الخادم أو عنوان IP',
    ru: 'Имя сервера или IP-адрес',
    zh: '服务器名称或 IP 地址',
  ),
  'You will be asked for credentials when you connect.': (
    ar: 'ستُطلب بيانات الدخول عند الاتصال.',
    ru: 'При подключении понадобятся данные для входа.',
    zh: '连接时需要输入登录信息。',
  ),
  'Cancel': (ar: 'إلغاء', ru: 'Отмена', zh: '取消'),
  'Enter only the server name or IP.': (
    ar: 'أدخل اسم الخادم أو عنوان IP فقط.',
    ru: 'Введите только имя сервера или IP-адрес.',
    zh: '请只输入服务器名称或 IP 地址。',
  ),
  'Add server': (ar: 'إضافة الخادم', ru: 'Добавить сервер', zh: '添加服务器'),
  'Paste one server link per line.': (
    ar: 'الصق رابط خادم واحدًا في كل سطر.',
    ru: 'По одной ссылке на сервер в каждой строке.',
    zh: '每行粘贴一个服务器链接。',
  ),
  'Import': (ar: 'استيراد', ru: 'Импорт', zh: '导入'),
  'Enter the HTTPS link from your provider. You can review the servers before saving.': (
    ar: 'أدخل رابط HTTPS من مزود الخدمة. يمكنك مراجعة الخوادم قبل حفظها.',
    ru: 'Введите ссылку HTTPS от провайдера. Перед сохранением можно проверить список серверов.',
    zh: '输入服务商提供的 HTTPS 链接。保存前可以查看服务器列表。',
  ),
  'Import {n} servers?': (
    ar: 'عدد الخوادم المراد استيرادها {n}. هل تريد المتابعة؟',
    ru: 'Импортировать серверы ({n})?',
    zh: '导入 {n} 台服务器？',
  ),
  '{n} can only be saved on this device.': (
    ar: 'خوادم يمكن حفظها فقط على هذا الجهاز دون الاتصال بها — {n}',
    ru: 'Можно только сохранить на этом устройстве — {n}.',
    zh: '其中 {n} 台在此设备上只能保存，无法连接。',
  ),
  'Existing servers stay saved. The VPN will not start automatically.': (
    ar: 'ستبقى الخوادم الحالية محفوظة ولن يبدأ VPN تلقائيًا.',
    ru: 'Сохранённые серверы останутся. VPN не запустится автоматически.',
    zh: '保留现有服务器，不会自动启动 VPN。',
  ),
  'Save servers': (ar: 'حفظ الخوادم', ru: 'Сохранить серверы', zh: '保存服务器'),
  'Preview': (ar: 'معاينة', ru: 'Просмотр', zh: '预览'),
  'Could not add server': (
    ar: 'تعذرت إضافة الخادم',
    ru: 'Не удалось добавить сервер',
    zh: '无法添加服务器',
  ),
  'Check the link or file with your provider.': (
    ar: 'تحقق من الرابط أو الملف مع مزود الخدمة.',
    ru: 'Уточните ссылку или файл у провайдера.',
    zh: '请向服务商核实链接或文件。',
  ),
  'Check the HTTPS link, internet access and device settings.': (
    ar: 'تحقق من رابط HTTPS والإنترنت وإعدادات الجهاز.',
    ru: 'Проверьте ссылку HTTPS, доступ в интернет и настройки устройства.',
    zh: '请检查 HTTPS 链接、网络连接和设备设置。',
  ),
  'OK': (ar: 'حسنًا', ru: 'ОК', zh: '确定'),
  'Delete server?': (
    ar: 'هل تريد حذف الخادم؟',
    ru: 'Удалить сервер?',
    zh: '删除服务器？',
  ),
  'Switch servers?': (
    ar: 'هل تريد تغيير الخادم؟',
    ru: 'Сменить сервер?',
    zh: '切换服务器？',
  ),
  'The current VPN will disconnect before the new one starts.': (
    ar: 'سيُقطع الاتصال الحالي قبل الاتصال بالخادم الجديد.',
    ru: 'Сначала VPN отключится от текущего сервера и затем подключится к новому.',
    zh: '将先断开当前 VPN，再连接新服务器。',
  ),
  'This will disconnect and remove the server from this device.': (
    ar: 'سيُقطع الاتصال ويُحذف الخادم من هذا الجهاز.',
    ru: 'Соединение прервётся, сервер будет удалён с устройства.',
    zh: '将断开连接并从此设备移除服务器。',
  ),
  'The saved server will be removed from this device.': (
    ar: 'سيُحذف الخادم المحفوظ من هذا الجهاز.',
    ru: 'Сервер будет удалён с этого устройства.',
    zh: '将从此设备移除已保存的服务器。',
  ),
  'Delete': (ar: 'حذف', ru: 'Удалить', zh: '删除'),
  'Switch': (ar: 'تغيير', ru: 'Сменить', zh: '切换'),
  'Could not change the server. Check your connection and try again.': (
    ar: 'تعذر تغيير الخادم. تحقق من اتصالك وحاول مجددًا.',
    ru: 'Не удалось сменить сервер. Проверьте сеть и повторите попытку.',
    zh: '无法切换服务器。请检查网络后重试。',
  ),
  'Servers': (ar: 'الخوادم', ru: 'Серверы', zh: '服务器'),
  'No saved servers': (
    ar: 'لا توجد خوادم محفوظة',
    ru: 'Нет сохранённых серверов',
    zh: '没有已保存的服务器',
  ),
  'Add a link or file from your VPN provider.': (
    ar: 'أضف رابطًا أو ملفًا من مزود VPN.',
    ru: 'Добавьте ссылку или файл от провайдера VPN.',
    zh: '添加 VPN 服务商提供的链接或文件。',
  ),
  'Search servers': (ar: 'البحث عن خادم', ru: 'Поиск серверов', zh: '搜索服务器'),
  'No matching servers': (
    ar: 'لا توجد نتائج مطابقة',
    ru: 'Серверы не найдены',
    zh: '没有匹配的服务器',
  ),
  'Unavailable on this device': (
    ar: 'غير متاح على هذا الجهاز',
    ru: 'Недоступно на этом устройстве',
    zh: '此设备不支持',
  ),
  'Server options': (ar: 'خيارات الخادم', ru: 'Параметры сервера', zh: '服务器选项'),
  'Choose': (ar: 'اختيار', ru: 'Выбрать', zh: '选择'),
  'Username': (ar: 'اسم المستخدم', ru: 'Имя пользователя', zh: '用户名'),
  'Password': (ar: 'كلمة المرور', ru: 'Пароль', zh: '密码'),
  'The system stores VPN credentials for this connection. Use a server with a trusted certificate.': (
    ar: 'يحفظ النظام بيانات دخول VPN لهذا الاتصال. استخدم خادمًا بشهادة موثوقة.',
    ru: 'Система сохранит данные входа для этого VPN. Используйте сервер с доверенным сертификатом.',
    zh: '系统会保存此 VPN 的登录凭据。请使用证书可信的服务器。',
  ),
  'IPsec pre-shared key': (
    ar: 'مفتاح IPsec المشترك مسبقًا',
    ru: 'Общий ключ IPsec',
    zh: 'IPsec 预共享密钥',
  ),
  'Private key password': (
    ar: 'كلمة مرور المفتاح الخاص',
    ru: 'Пароль закрытого ключа',
    zh: '私钥密码',
  ),
  'Connect': (ar: 'اتصال', ru: 'Подключить', zh: '连接'),
  'Connected': (ar: 'متصل', ru: 'Подключено', zh: '已连接'),
  'Connecting…': (ar: 'جارٍ الاتصال…', ru: 'Подключение…', zh: '正在连接…'),
  'Disconnecting…': (ar: 'جارٍ قطع الاتصال…', ru: 'Отключение…', zh: '正在断开…'),
  'Check connection': (
    ar: 'تحقق من الاتصال',
    ru: 'Проверьте подключение',
    zh: '检查连接',
  ),
  'Couldn’t connect': (
    ar: 'تعذر الاتصال',
    ru: 'Не удалось подключиться',
    zh: '连接失败',
  ),
  'Not connected': (ar: 'غير متصل', ru: 'Нет подключения', zh: '未连接'),
  'Your VPN is on.': (ar: 'اتصال VPN نشط.', ru: 'VPN включён.', zh: 'VPN 已开启。'),
  'You can cancel at any time.': (
    ar: 'يمكنك الإلغاء في أي وقت.',
    ru: 'Можно отменить в любой момент.',
    zh: '可以随时取消。',
  ),
  'Please wait a moment.': (
    ar: 'يرجى الانتظار قليلًا.',
    ru: 'Подождите немного.',
    zh: '请稍候。',
  ),
  'Try disconnecting again.': (
    ar: 'حاول قطع الاتصال مجددًا.',
    ru: 'Попробуйте отключиться ещё раз.',
    zh: '请再次尝试断开。',
  ),
  'Check your internet or choose another server.': (
    ar: 'تحقق من الإنترنت أو اختر خادمًا آخر.',
    ru: 'Проверьте интернет или выберите другой сервер.',
    zh: '请检查网络或选择其他服务器。',
  ),
  'Add a server to get started.': (
    ar: 'أضف خادمًا للبدء.',
    ru: 'Чтобы начать, добавьте сервер.',
    zh: '请先添加服务器。',
  ),
  'Choose a server supported by this device.': (
    ar: 'اختر خادمًا متوافقًا مع جهازك.',
    ru: 'Выберите сервер, который поддерживает устройство.',
    zh: '请选择此设备支持的服务器。',
  ),
  'Tap Connect when you’re ready.': (
    ar: 'اضغط على «اتصال» عندما تكون مستعدًا.',
    ru: 'Когда будете готовы, нажмите «Подключить».',
    zh: '准备好后，点按“连接”。',
  ),
  'Disconnect': (ar: 'قطع الاتصال', ru: 'Отключить', zh: '断开连接'),
  'Retry disconnect': (
    ar: 'إعادة قطع الاتصال',
    ru: 'Отключить ещё раз',
    zh: '再次断开',
  ),
  'Choose another server': (
    ar: 'اختيار خادم آخر',
    ru: 'Другой сервер',
    zh: '选择其他服务器',
  ),
  'Try again': (ar: 'إعادة المحاولة', ru: 'Повторить', zh: '重试'),
  'How to connect': (ar: 'طريقة الاتصال', ru: 'Как подключиться', zh: '连接帮助'),
  'Unavailable': (ar: 'غير متاح', ru: 'Недоступно', zh: '不可用'),
  'Selected server': (ar: 'الخادم المحدد', ru: 'Выбранный сервер', zh: '所选服务器'),
  'I have a subscription link': (
    ar: 'لدي رابط اشتراك',
    ru: 'У меня есть ссылка на подписку',
    zh: '我有订阅链接',
  ),
  'View error details': (
    ar: 'عرض تفاصيل الخطأ',
    ru: 'Подробности ошибки',
    zh: '查看错误详情',
  ),
  'Connection details': (
    ar: 'تفاصيل الاتصال',
    ru: 'Сведения о подключении',
    zh: '连接详情',
  ),
  'Copy the link your VPN provider sent you, or save the file.': (
    ar: 'انسخ رابط مزود VPN أو احفظ الملف.',
    ru: 'Скопируйте ссылку от провайдера VPN или сохраните файл.',
    zh: '复制 VPN 服务商提供的链接或保存文件。',
  ),
  'Choose Add a server. Select the link or file option.': (
    ar: 'اضغط على «إضافة خادم» واختر الرابط أو الملف.',
    ru: 'Нажмите «Добавить сервер» и выберите ссылку или файл.',
    zh: '点按“添加服务器”，选择链接或文件。',
  ),
  'Choose your server, tap Connect and approve the system VPN request.': (
    ar: 'اختر الخادم واضغط على «اتصال» واسمح للنظام بتشغيل VPN.',
    ru: 'Выберите сервер, нажмите «Подключить» и разрешите системе запустить VPN.',
    zh: '选择服务器，点按“连接”，然后批准系统的 VPN 请求。',
  ),
  'To stop, return here and tap Disconnect.': (
    ar: 'للإيقاف، عُد إلى هنا واضغط على «قطع الاتصال».',
    ru: 'Чтобы завершить сеанс, вернитесь сюда и нажмите «Отключить».',
    zh: '要停止使用，请返回此处点按“断开连接”。',
  ),
  'My subscription': (ar: 'اشتراكي', ru: 'Моя подписка', zh: '我的订阅'),
  'Error': (ar: 'خطأ', ru: 'Ошибка', zh: '错误'),
  'Server': (ar: 'الخادم', ru: 'Сервер', zh: '服务器'),
  'Protocol': (ar: 'البروتوكول', ru: 'Протокол', zh: '协议'),
  'Engine': (ar: 'المحرك', ru: 'Модуль', zh: '引擎'),
  'Latency': (ar: 'زمن الاستجابة', ru: 'Задержка', zh: '延迟'),
  'HTTPS check': (ar: 'فحص HTTPS', ru: 'Проверка HTTPS', zh: 'HTTPS 检查'),
  'Passed': (ar: 'ناجح', ru: 'Успешно', zh: '通过'),
  'Not verified': (ar: 'لم يتم التحقق', ru: 'Не проверено', zh: '未验证'),
  'Download': (ar: 'تنزيل', ru: 'Получено', zh: '下载'),
  'Upload': (ar: 'رفع', ru: 'Отправлено', zh: '上传'),
  'Close': (ar: 'إغلاق', ru: 'Закрыть', zh: '关闭'),
  'Language': (ar: 'اللغة', ru: 'Язык', zh: '语言'),
  'VPN and purchases are off.': (
    ar: 'تم تعطيل VPN والمشتريات.',
    ru: 'VPN и покупки отключены.',
    zh: 'VPN 和购买功能已关闭。',
  ),
  'Review privacy notice': (
    ar: 'مراجعة إشعار الخصوصية',
    ru: 'Открыть уведомление о конфиденциальности',
    zh: '查看隐私说明',
  ),
  'Before you connect': (
    ar: 'قبل الاتصال',
    ru: 'Перед подключением',
    zh: '连接之前',
  ),
  'VPN access': (ar: 'إذن استخدام VPN', ru: 'Доступ к VPN', zh: 'VPN 权限'),
  'With your permission, Android VpnService or your system VPN routes internet traffic and DNS through your server. It may see your IP, connection times and destinations. Optional direct routes expose your IP to those sites. Use a trusted provider. We don’t use traffic for ads.': (
    ar: 'بإذنك، تمرّر خدمة Android VpnService أو خدمة VPN في النظام حركة الإنترنت وطلبات DNS عبر خادمك. قد يرى المزوّد عنوان IP وأوقات الاتصال والوجهات. تكشف المسارات المباشرة الاختيارية عنوانك لتلك المواقع. استخدم مزوّدًا موثوقًا. لا نستخدم حركة الإنترنت للإعلانات.',
    ru: 'С вашего разрешения Android VpnService или системная служба VPN направляет трафик и запросы DNS через выбранный сервер. Провайдер может видеть ваш IP, время подключения и адреса сайтов. При прямом доступе сайты видят ваш IP. Выбирайте надёжного провайдера. Мы не используем трафик для рекламы.',
    zh: '经您允许，Android VpnService 或系统 VPN 将通过所选服务器传输网络流量和 DNS 请求。服务商可能看到您的 IP、连接时间和访问目标。启用直连后，相关网站可以看到您的真实 IP。请选择可信的服务商。我们不会将流量用于广告。',
  ),
  'Your information': (ar: 'معلوماتك', ru: 'Ваши данные', zh: '您的信息'),
  'Profiles and keys use secure device storage. Opening a subscription link contacts its provider. The optional speed check contacts Google through the VPN.': (
    ar: 'تُحفظ الإعدادات والمفاتيح في مساحة آمنة على الجهاز. يؤدي فتح رابط الاشتراك إلى الاتصال بالمزوّد. يتصل الفحص الاختياري للاستجابة بخدمة Google عبر VPN.',
    ru: 'Профили и ключи хранятся в защищённом хранилище устройства. При открытии ссылки на подписку приложение обращается к провайдеру. Необязательная проверка задержки обращается к Google через VPN.',
    zh: '配置和密钥保存在设备的安全存储中。打开订阅链接会访问服务商。可选的延迟检查会通过 VPN 访问 Google。',
  ),
  'Optional purchases': (
    ar: 'مشتريات اختيارية',
    ru: 'Покупки по желанию',
    zh: '可选购买',
  ),
  'When enabled, PVNetwork receives your sign-in code to verify your account and the product ID and receipt to confirm payment. Signing out clears the local code. You can remove saved servers separately.': (
    ar: 'عند تفعيل الشراء، تتلقى PVNetwork رمز الدخول للتحقق من الحساب ومعرّف المنتج والإيصال لتأكيد الدفع. يمحو تسجيل الخروج الرمز من الجهاز. يمكنك حذف الخوادم المحفوظة بشكل منفصل.',
    ru: 'Если покупки доступны, PVNetwork получает код входа для проверки аккаунта, а также идентификатор товара и чек для подтверждения платежа. При выходе код удаляется с устройства. Сохранённые серверы можно удалить отдельно.',
    zh: '启用购买后，PVNetwork 会接收登录码来验证账号，并通过商品编号和收据确认付款。退出登录会清除本机登录码。您可以另行删除已保存的服务器。',
  ),
  'Could not access secure storage. Please retry.': (
    ar: 'تعذر الوصول إلى التخزين الآمن. حاول مجددًا.',
    ru: 'Нет доступа к защищённому хранилищу. Повторите попытку.',
    zh: '无法访问安全存储。请重试。',
  ),
  'Please wait…': (ar: 'يرجى الانتظار…', ru: 'Подождите…', zh: '请稍候…'),
  'Agree and continue': (
    ar: 'موافقة ومتابعة',
    ru: 'Принять и продолжить',
    zh: '同意并继续',
  ),
  'Decline': (ar: 'رفض', ru: 'Отказаться', zh: '拒绝'),
  'Could not save this setting.': (
    ar: 'تعذر حفظ الإعداد.',
    ru: 'Не удалось сохранить настройку.',
    zh: '无法保存此设置。',
  ),
  'Settings': (ar: 'الإعدادات', ru: 'Настройки', zh: '设置'),
  'System': (ar: 'حسب النظام', ru: 'Как в системе', zh: '跟随系统'),
  'Internet routing': (ar: 'توجيه الإنترنت', ru: 'Маршрутизация', zh: '网络分流'),
  'All internet through VPN': (
    ar: 'كل الإنترنت عبر VPN',
    ru: 'Весь интернет через VPN',
    zh: '所有互联网流量通过 VPN',
  ),
  'Iran directly': (ar: 'إيران مباشرة', ru: 'Иран напрямую', zh: '伊朗直连'),
  'Iraq directly': (ar: 'العراق مباشرة', ru: 'Ирак напрямую', zh: '伊拉克直连'),
  'China directly': (ar: 'الصين مباشرة', ru: 'Китай напрямую', zh: '中国直连'),
  'Russia directly': (ar: 'روسيا مباشرة', ru: 'Россия напрямую', zh: '俄罗斯直连'),
  'From the next Xray connection, local domains and IP ranges for the selected country bypass the VPN. These sites see your real IP. Country lists are approximate. Other traffic stays in the VPN. WireGuard and other engines are unchanged.': (
    ar: 'بدءًا من اتصال Xray التالي، تمرّ نطاقات البلد المختار وعناوين IP المحلية مباشرةً دون VPN. سترى هذه المواقع عنوان IP الحقيقي. قوائم البلدان تقريبية. تبقى بقية الحركة عبر VPN. لا يتغير WireGuard أو أي محرك آخر.',
    ru: 'При следующем подключении Xray домены и IP-адреса выбранной страны будут открываться напрямую. Эти сайты увидят ваш настоящий IP. Списки стран приблизительны. Остальной трафик останется в VPN. На WireGuard и другие модули настройка не влияет.',
    zh: '从下次 Xray 连接起，所选国家的域名和 IP 网段将直连。这些网站能看到您的真实 IP。国家列表仅供参考。其他流量仍通过 VPN。WireGuard 和其他引擎不受影响。',
  ),
  'Appearance': (ar: 'المظهر', ru: 'Оформление', zh: '外观'),
  'Dark': (ar: 'داكن', ru: 'Тёмное', zh: '深色'),
  'Light': (ar: 'فاتح', ru: 'Светлое', zh: '浅色'),
  'Check response time': (
    ar: 'فحص زمن الاستجابة',
    ru: 'Проверять задержку',
    zh: '检查响应时间',
  ),
  'While connected, make an HTTPS request to Google through the tunnel at most once every 30 seconds.': (
    ar: 'أثناء الاتصال يُرسل طلب HTTPS إلى Google عبر النفق مرة واحدة على الأكثر كل 30 ثانية.',
    ru: 'При активном соединении отправлять запрос HTTPS в Google через VPN не чаще одного раза в 30 секунд.',
    zh: '连接时通过 VPN 向 Google 发送 HTTPS 请求，每 30 秒最多一次。',
  ),
  'Check VPN engines': (
    ar: 'فحص محركات VPN',
    ru: 'Проверить модули VPN',
    zh: '检查 VPN 引擎',
  ),
  'Checks local components without connecting.': (
    ar: 'يفحص مكونات الجهاز دون اتصال.',
    ru: 'Проверка компонентов устройства без подключения.',
    zh: '无需连接即可检查本地组件。',
  ),
  'On this device': (ar: 'على هذا الجهاز', ru: 'На этом устройстве', zh: '此设备'),
  'About and licenses': (
    ar: 'حول التطبيق والتراخيص',
    ru: 'О приложении и лицензии',
    zh: '关于与许可',
  ),
  'PVNetwork 0.6.0 • Testing': (
    ar: 'PVNetwork 0.6.0 • تجريبي',
    ru: 'PVNetwork 0.6.0 • Тестовая версия',
    zh: 'PVNetwork 0.6.0 • 测试版',
  ),
  'Home': (ar: 'الرئيسية', ru: 'Главная', zh: '主页'),
  'Buy': (ar: 'شراء', ru: 'Купить', zh: '购买'),
  'Plans': (ar: 'الباقات', ru: 'Тарифы', zh: '套餐'),
  'Buy a plan': (ar: 'شراء باقة', ru: 'Купить тариф', zh: '购买套餐'),
  'My plan': (ar: 'باقتي', ru: 'Мой тариф', zh: '我的套餐'),
  'PVNetwork plans': (
    ar: 'باقات PVNetwork',
    ru: 'Тарифы PVNetwork',
    zh: 'PVNetwork 套餐',
  ),
  'Have a subscription?': (
    ar: 'هل لديك اشتراك؟',
    ru: 'Уже есть подписка?',
    zh: '已有订阅？',
  ),
  'Choose a plan or restore a purchase.': (
    ar: 'اختر باقة أو استعد عملية شراء.',
    ru: 'Выберите тариф или восстановите покупку.',
    zh: '选择套餐或恢复购买。',
  ),
  'Sign in to see prices and buy a plan.': (
    ar: 'سجّل الدخول لعرض الأسعار وشراء باقة.',
    ru: 'Войдите, чтобы увидеть цены и купить тариф.',
    zh: '登录后查看价格并购买套餐。',
  ),
  'Order on Telegram, then add your subscription link here.': (
    ar: 'اطلب عبر تيليجرام ثم أضف رابط الاشتراك هنا.',
    ru: 'Оформите заказ в Telegram и добавьте сюда ссылку на подписку.',
    zh: '通过 Telegram 订购，然后在此处添加订阅链接。',
  ),
  'Add your subscription link below. New plans are currently unavailable.': (
    ar: 'أضف رابط اشتراكك أدناه. لا تتوفر باقات جديدة حاليًا.',
    ru: 'Добавьте ссылку на подписку ниже. Новых тарифов пока нет.',
    zh: '请在下方添加订阅链接。目前没有可购买的新套餐。',
  ),
  'Sign in to buy': (ar: 'الدخول للشراء', ru: 'Войти для покупки', zh: '登录购买'),
  'Telegram did not open': (
    ar: 'تعذر فتح تيليجرام',
    ru: 'Не удалось открыть Telegram',
    zh: '无法打开 Telegram',
  ),
  'Copy this link and open it in a browser.': (
    ar: 'انسخ الرابط وافتحه في المتصفح.',
    ru: 'Скопируйте ссылку и откройте её в браузере.',
    zh: '请复制链接并在浏览器中打开。',
  ),
  'Buy on Telegram': (
    ar: 'الشراء عبر تيليجرام',
    ru: 'Купить в Telegram',
    zh: '通过 Telegram 购买',
  ),
  'Import subscription': (
    ar: 'إضافة اشتراك',
    ru: 'Добавить подписку',
    zh: '导入订阅',
  ),
  'Sign out': (ar: 'تسجيل الخروج', ru: 'Выйти', zh: '退出登录'),
  'Restore this plan': (
    ar: 'استعادة هذه الباقة',
    ru: 'Восстановить тариф',
    zh: '恢复此套餐',
  ),
  'Restore purchases': (
    ar: 'استعادة المشتريات',
    ru: 'Восстановить покупки',
    zh: '恢复购买',
  ),
  'Refresh plans': (ar: 'تحديث الباقات', ru: 'Обновить тарифы', zh: '刷新套餐'),
  'PVNetwork sign-in': (
    ar: 'تسجيل الدخول إلى PVNetwork',
    ru: 'Вход в PVNetwork',
    zh: '登录 PVNetwork',
  ),
  'Enter your private account code. It will be stored in secure device storage. Personal profiles work without an account.': (
    ar: 'أدخل رمز حسابك الخاص. سيُحفظ في التخزين الآمن للجهاز. يمكنك استخدام إعداداتك الخاصة دون حساب.',
    ru: 'Введите личный код аккаунта. Он останется в защищённом хранилище устройства. Для собственных профилей аккаунт не нужен.',
    zh: '请输入个人账号代码。该代码将保存在设备的安全存储中。使用个人配置无需账号。',
  ),
  'Account code': (ar: 'رمز الحساب', ru: 'Код аккаунта', zh: '账号代码'),
  'Sign in': (ar: 'تسجيل الدخول', ru: 'Войти', zh: '登录'),
  'Sign-in failed. Check your code and try again.': (
    ar: 'تعذر الدخول. تحقق من الرمز وحاول مجددًا.',
    ru: 'Не удалось войти. Проверьте код и повторите попытку.',
    zh: '登录失败。请检查代码后重试。',
  ),
  'Signed out. Saved connections remain on this device.': (
    ar: 'تم تسجيل الخروج. بقيت الاتصالات المحفوظة على الجهاز.',
    ru: 'Вы вышли. Сохранённые подключения остались на устройстве.',
    zh: '已退出登录。保存的连接仍保留在设备上。',
  ),
  'Could not clear the account from secure storage.': (
    ar: 'تعذر مسح الحساب من التخزين الآمن.',
    ru: 'Не удалось удалить аккаунт из защищённого хранилища.',
    zh: '无法从安全存储中移除账号。',
  ),
  'Your service is ready in Connections.': (
    ar: 'خدمتك جاهزة في قسم الخوادم.',
    ru: 'Услуга доступна в разделе «Серверы».',
    zh: '服务已就绪，请前往“服务器”。',
  ),
  'No verified purchase could be restored for this plan.': (
    ar: 'لم نعثر على عملية شراء مؤكدة لاستعادة هذه الباقة.',
    ru: 'Для этого тарифа не найдено подтверждённых покупок.',
    zh: '此套餐没有可恢复的已验证购买。',
  ),
  'No plans available in this storefront.': (
    ar: 'لا توجد باقات في هذا المتجر.',
    ru: 'В этом магазине нет доступных тарифов.',
    zh: '当前商店没有可用套餐。',
  ),
  'Billing unavailable.': (
    ar: 'الدفع غير متاح.',
    ru: 'Оплата недоступна.',
    zh: '暂时无法付款。',
  ),
  'Could not load plans. Please try again.': (
    ar: 'تعذر تحميل الباقات. حاول مجددًا.',
    ru: 'Не удалось загрузить тарифы. Повторите попытку.',
    zh: '无法加载套餐，请重试。',
  ),
  'Could not open checkout.': (
    ar: 'تعذر فتح صفحة الدفع.',
    ru: 'Не удалось открыть страницу оплаты.',
    zh: '无法打开付款页面。',
  ),
  'Restore requested. Purchases will appear after verification.': (
    ar: 'طُلبت استعادة المشتريات. ستظهر بعد التحقق.',
    ru: 'Запрошено восстановление. Покупки появятся после проверки.',
    zh: '已请求恢复购买。验证后将显示购买记录。',
  ),
  'Awaiting store confirmation.': (
    ar: 'بانتظار تأكيد المتجر.',
    ru: 'Ожидание подтверждения магазина.',
    zh: '正在等待商店确认。',
  ),
  'Purchase cancelled or unsuccessful.': (
    ar: 'أُلغيت عملية الشراء أو لم تنجح.',
    ru: 'Покупка отменена или не удалась.',
    zh: '购买已取消或失败。',
  ),
  'Service activation pending. Use Restore purchases before buying again.': (
    ar: 'جارٍ تفعيل الخدمة. استخدم استعادة المشتريات قبل الشراء مجددًا.',
    ru: 'Идёт активация. Восстановите покупки, прежде чем покупать снова.',
    zh: '服务正在激活。请先恢复购买，再考虑重新购买。',
  ),
};
