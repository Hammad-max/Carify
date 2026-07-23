import 'package:flutter/cupertino.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/shareprefs_service.dart';
import '../../common/apihelper/apihelper.dart';
import '../../common/customwidget/snakbar_helper.dart';
import '../home/home_view.dart';

class CartViewModel extends BaseViewModel {
  final _navigationService = locator<NavigationService>();
  final sharedpref = locator<ShareprefsService>();

  String total = "0";

  Future? _allcartF;
  Future get allcartFuture => _allcartF ??= ApiHelper.allcart();

  void refreshAllcart() {
    _allcartF = ApiHelper.allcart();
    notifyListeners();
  }

  void removeFromCart(String id) {
    ApiHelper.deletecart(id);
    refreshAllcart();
  }

  void increaseQuantity(String id, String q) {
    ApiHelper.changecartproduct(id, q);
    refreshAllcart();
  }

  void decreaseQuantity(String id, String q) {
    if (int.parse(q) < 1) return;
    ApiHelper.changecartproduct(id, q);
    refreshAllcart();
  }

  Future<void> checkout(BuildContext context) async {
    displayProgress(context);
    // Server uses the caller's uid from the auth token; nothing to pass.
    await ApiHelper.checkout();
    if (!context.mounted) return;
    hideProgress(context);
    refreshAllcart();
  }

  void toHomeView() {
    _navigationService.replaceWithTransition(
      HomeView(),
      routeName: Routes.homeView,
      transitionStyle: Transition.leftToRight,
    );
  }

  Future<void> up() async {
    await Future.delayed(Duration(seconds: 1));
    notifyListeners();
  }
}
