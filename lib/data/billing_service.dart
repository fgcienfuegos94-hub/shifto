import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BillingService extends ChangeNotifier {
  BillingService._();
  static final BillingService instance = BillingService._();

  /// ID exacto del producto único que crearás en Google Play Console.
  static const String proProductId = 'shifto_pro_unlock';
  static const String _prefPurchasedKey = 'gp_pro_unlocked_v1';

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  bool _initialized = false;
  bool _storeAvailable = false;
  bool _isPurchased = false;
  bool _busy = false;
  ProductDetails? _proProduct;
  String? _statusMessage;

  bool get storeAvailable => _storeAvailable;
  bool get isPurchased => _isPurchased;
  bool get busy => _busy;
  ProductDetails? get proProduct => _proProduct;
  String get priceLabel => _proProduct?.price ?? '2,99 €';
  String? get statusMessage => _statusMessage;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    final prefs = await SharedPreferences.getInstance();
    _isPurchased = prefs.getBool(_prefPurchasedKey) ?? false;
    notifyListeners();

    try {
      _storeAvailable = await _iap.isAvailable();
      if (!_storeAvailable) {
        notifyListeners();
        return;
      }

      _sub = _iap.purchaseStream.listen(
        _onPurchaseUpdates,
        onError: (Object err) {
          _busy = false;
          _statusMessage = err.toString();
          notifyListeners();
        },
      );

      final response = await _iap.queryProductDetails({proProductId});
      if (response.productDetails.isNotEmpty) {
        _proProduct = response.productDetails.first;
      }
      notifyListeners();
    } catch (_) {
      _storeAvailable = false;
      notifyListeners();
    }
  }

  Future<void> _onPurchaseUpdates(List<PurchaseDetails> purchases) async {
    bool unlockedNow = false;
    for (final purchase in purchases) {
      if (purchase.productID != proProductId) continue;

      switch (purchase.status) {
        case PurchaseStatus.pending:
          _busy = true;
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          unlockedNow = true;
          _busy = false;
          _statusMessage = null;
          break;
        case PurchaseStatus.error:
          _busy = false;
          _statusMessage = purchase.error?.message ?? 'Error en la compra.';
          break;
        case PurchaseStatus.canceled:
          _busy = false;
          _statusMessage = null;
          break;
      }

      if (purchase.pendingCompletePurchase) {
        try {
          await _iap.completePurchase(purchase);
        } catch (_) {}
      }
    }

    if (unlockedNow && !_isPurchased) {
      _isPurchased = true;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefPurchasedKey, true);
    }
    notifyListeners();
  }

  Future<void> buyPro() async {
    _statusMessage = null;
    if (!_storeAvailable || _proProduct == null) {
      _statusMessage = 'Compra disponible al instalar Shifto desde Google Play Store.';
      notifyListeners();
      return;
    }
    _busy = true;
    notifyListeners();
    try {
      final param = PurchaseParam(productDetails: _proProduct!);
      final launched = await _iap.buyNonConsumable(purchaseParam: param);
      if (!launched) {
        _busy = false;
        _statusMessage = 'No se pudo iniciar la compra en Google Play.';
        notifyListeners();
      }
    } catch (e) {
      _busy = false;
      _statusMessage = e.toString();
      notifyListeners();
    }
  }

  Future<void> restorePurchases() async {
    _statusMessage = null;
    if (!_storeAvailable) {
      _statusMessage = 'Google Play Store no está disponible en este dispositivo.';
      notifyListeners();
      return;
    }
    _busy = true;
    notifyListeners();
    try {
      await _iap.restorePurchases();
      await Future<void>.delayed(const Duration(seconds: 2));
      if (_busy) {
        _busy = false;
        if (!_isPurchased) {
          _statusMessage = 'No se encontraron compras previas en esta cuenta.';
        }
        notifyListeners();
      }
    } catch (e) {
      _busy = false;
      _statusMessage = e.toString();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
