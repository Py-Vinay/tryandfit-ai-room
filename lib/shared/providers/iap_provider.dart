import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../../core/constants/app_constants.dart';
import '../services/firestore_service.dart';

/// Credits awarded on a successful consumable purchase.
/// Subscription grants 999 as a placeholder until Firestore-backed
/// unlimited access is implemented.
const _productCredits = {
  AppConfig.packStarterId: 10,
  AppConfig.packProId: 50,
  AppConfig.packPowerId: 150,
  AppConfig.subUnlimitedMonthlyId: 999,
};

class IapState {
  const IapState({this.pendingProductId, this.errorMessage});
  final String? pendingProductId;
  final String? errorMessage;
  bool get isPurchasing => pendingProductId != null;
  bool isPendingFor(String productId) => pendingProductId == productId;
}

class IapNotifier extends StateNotifier<IapState> {
  IapNotifier(this._ref) : super(const IapState()) {
    _listenToPurchaseStream();
  }

  final Ref _ref;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  void _listenToPurchaseStream() {
    if (kIsWeb) return;
    try {
      _purchaseSub = InAppPurchase.instance.purchaseStream.listen(
        _handlePurchaseUpdates,
        onError: (_) => state = const IapState(errorMessage: 'Store connection error'),
      );
    } catch (_) {}
  }

  Future<void> buy(String productId) async {
    if (kIsWeb) return;

    bool available = false;
    try {
      available = await InAppPurchase.instance.isAvailable();
    } catch (_) {}
    if (!available) {
      state = const IapState(errorMessage: 'Store is not available on this device');
      return;
    }

    final response = await InAppPurchase.instance
        .queryProductDetails({productId});

    if (response.productDetails.isEmpty) {
      state = const IapState(
          errorMessage: 'Product not found — Play Console setup needed');
      return;
    }

    state = IapState(pendingProductId: productId);
    final product = response.productDetails.first;
    final param = PurchaseParam(productDetails: product);

    try {
      if (productId == AppConfig.subUnlimitedMonthlyId) {
        await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
      } else {
        await InAppPurchase.instance.buyConsumable(purchaseParam: param);
      }
    } catch (e) {
      state = IapState(errorMessage: e.toString());
    }
  }

  Future<void> _handlePurchaseUpdates(
      List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      switch (purchase.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          final credits = _productCredits[purchase.productID];
          if (credits != null) {
            final uid = FirebaseAuth.instance.currentUser?.uid;
            if (uid != null) {
              await _ref.read(firestoreServiceProvider).addCredits(
                    uid, credits,
                    productId: purchase.productID,
                  );
            }
          }
          await InAppPurchase.instance.completePurchase(purchase);
          state = const IapState();
          break;
        case PurchaseStatus.error:
          state = IapState(
              errorMessage: purchase.error?.message ?? 'Purchase failed');
          break;
        case PurchaseStatus.canceled:
          state = const IapState();
          break;
        case PurchaseStatus.pending:
          break;
      }
    }
  }

  void clearError() => state = const IapState();

  @override
  void dispose() {
    _purchaseSub?.cancel();
    super.dispose();
  }
}

/// Whether the device's store (Play Store / App Store) is reachable.
/// Always false on web.
final iapAvailableProvider = FutureProvider<bool>((ref) async {
  if (kIsWeb) return false;
  try {
    return await InAppPurchase.instance.isAvailable();
  } catch (_) {
    return false;
  }
});

final iapProvider = StateNotifierProvider<IapNotifier, IapState>(
  (ref) => IapNotifier(ref),
);
