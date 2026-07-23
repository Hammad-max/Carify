import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/shareprefs_service.dart';
import '../../common/apihelper/apihelper.dart';
import '../chat/allchat/allchat_view.dart';
import '../orders/orders_view.dart';
import '../productdetails/productdetails_view.dart';

class ShopkeeperViewModel extends BaseViewModel {
  final _navigationService = locator<NavigationService>();
  final sharedpref = locator<ShareprefsService>();
  TextEditingController search = TextEditingController();

  Future<List>? _allProductsF;
  Future<List> get allProductsFuture =>
      _allProductsF ??= ApiHelper.allProducts();

  void refreshProducts() {
    _allProductsF = ApiHelper.allProducts();
    notifyListeners();
  }

  void logout() {
    _navigationService.clearStackAndShow(Routes.loginView);
  }

  Future<void> productDetails(Map data) async {
    await _navigationService.navigateWithTransition(
        ProductdetailsView(
          details: data,
        ),
        routeName: Routes.cardetailsView,
        transitionStyle: Transition.rightToLeft);
    refreshProducts();
  }

  void allChats() {
    _navigationService.navigateWithTransition(const AllchatView(),
        routeName: Routes.allchatView, transitionStyle: Transition.rightToLeft);
  }

  void orders() {
    _navigationService.navigateWithTransition(
      OrdersView(),
      routeName: Routes.ordersView,
      transitionStyle: Transition.leftToRight,
    );
  }
}
