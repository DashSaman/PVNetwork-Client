import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../controller.dart';
import 'catalog.dart';

class StoreController extends ChangeNotifier {
  StoreController(this.controller);
  final PVController controller;
  final gateway = StoreGateway.configured(const String.fromEnvironment('PV_STORE_ORIGIN'));
  final channel = Platform.isAndroid
      ? 'play'
      : (Platform.isIOS || Platform.isMacOS)
      ? 'apple'
      : Platform.isWindows
      ? 'windows'
      : '';
  StreamSubscription<List<PurchaseDetails>>? _stream;
  Future<void> _serial = Future.value();
  List<ProductDetails> products = [];
  List<String> windowsIds = [];
  String? message;
  bool busy = false;
  bool get available => gateway != null && channel.isNotEmpty;
  bool get mobile => channel == 'apple' || channel == 'play';
  void initialize() {
    if (!available || !mobile || _stream != null) return;
    _stream = InAppPurchase.instance.purchaseStream.listen((batch) {
      for (final item in batch) {
        _serial = _serial.then((_) => _receive(item));
      }
    }, onError: (Object _) => _finish('Store connection failed. Try restoring purchases.'));
  }

  void _finish(String? text) {
    message = text;
    busy = false;
    notifyListeners();
  }

  Future<void> refresh() async {
    if (!available || busy) return;
    busy = true;
    message = null;
    products = [];
    windowsIds = [];
    notifyListeners();
    try {
      final catalog = await gateway!.catalog();
      if (mobile) {
        final billing = InAppPurchase.instance;
        if (!await billing.isAvailable()) {
          _finish('Billing unavailable.');
          return;
        }
        final country = await billing.countryCode();
        final ids = catalog.products(country, channel);
        if (ids.isNotEmpty) {
          final result = await billing.queryProductDetails(ids);
          if (result.error != null) throw StateError('Billing unavailable.');
          products = result.productDetails.where((p) => ids.contains(p.id)).toList();
        }
      } else {
        // Only a display hint. The checkout must verify eligibility on the server.
        final country = Platform.localeName.split(RegExp('[-_]')).last;
        windowsIds = catalog.products(country, channel).toList();
      }
      _finish(products.isEmpty && windowsIds.isEmpty ? 'No plans available in this storefront.' : null);
    } catch (_) {
      _finish('Could not load plans. Please try again.');
    }
  }

  Future<void> purchase(ProductDetails product) async {
    if (!available || !mobile || busy || !products.contains(product)) return;
    busy = true;
    notifyListeners();
    try {
      final started = await InAppPurchase.instance.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
      if (!started) _finish('Purchase did not start.');
    } catch (_) {
      _finish('Purchase unavailable.');
    }
  }

  Future<void> openCheckout(String id) async {
    if (!available || channel != 'windows' || !windowsIds.contains(id)) return;
    try {
      final target = gateway!.origin.replace(pathSegments: ['checkout', id]);
      if (!await launchUrl(target, mode: LaunchMode.externalApplication)) throw StateError('Unavailable');
    } catch (_) {
      _finish('Could not open checkout.');
    }
  }

  Future<void> restore() async {
    if (!available || !mobile || busy) return;
    busy = true;
    notifyListeners();
    try {
      await InAppPurchase.instance.restorePurchases();
      _finish('Restore requested. Purchases will appear after verification.');
    } catch (_) {
      _finish('Restore failed. Please retry.');
    }
  }

  Future<void> _receive(PurchaseDetails item) async {
    if (item.status == PurchaseStatus.pending) {
      _finish('Awaiting store confirmation.');
      return;
    }
    if (item.status == PurchaseStatus.canceled || item.status == PurchaseStatus.error) {
      _finish('Purchase cancelled or unsuccessful.');
      return;
    }
    try {
      final profile = await gateway!.redeem(
        channel,
        item.productID,
        item.verificationData.serverVerificationData,
        item.purchaseID,
      );
      await controller.deliverProfile(profile);
      if (item.pendingCompletePurchase) await InAppPurchase.instance.completePurchase(item);
      _finish('Your service is ready in Connections.');
    } catch (_) {
      _finish('Service activation pending. Use Restore purchases before buying again.');
    }
  }

  @override
  void dispose() {
    _stream?.cancel();
    super.dispose();
  }
}
