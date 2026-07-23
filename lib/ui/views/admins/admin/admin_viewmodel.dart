import 'package:carify/ui/views/cardetails/cardetails_view.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../../app/app.locator.dart';
import '../../../../app/app.router.dart';
import '../../../../services/shareprefs_service.dart';
import '../../../common/apihelper/apihelper.dart';
import '../../chat/allchat/allchat_view.dart';
import '../../productdetails/productdetails_view.dart';

class AdminViewModel extends BaseViewModel {
  final _navigationService = locator<NavigationService>();
  final sharedpref = locator<ShareprefsService>();

  String type = 'Cars';

  Future<List>? _carsF;
  Future<List> get carsFuture => _carsF ??= ApiHelper.allCar();
  void refreshCars() {
    _carsF = ApiHelper.allCar();
    notifyListeners();
  }

  Future<List>? _productsF;
  Future<List> get productsFuture => _productsF ??= ApiHelper.allProducts();
  void refreshProducts() {
    _productsF = ApiHelper.allProducts();
    notifyListeners();
  }

  void logout() {
    _navigationService.clearStackAndShow(Routes.loginView);
  }

  Future<void> carDetails(Map data) async {
    await _navigationService.navigateWithTransition(
        CardetailsView(
          details: data,
          type: "a",
        ),
        routeName: Routes.cardetailsView,
        transitionStyle: Transition.rightToLeft);
    refreshCars();
    notifyListeners();
  }

  Future<void> productDetails(Map data) async {
    await _navigationService.navigateWithTransition(
        ProductdetailsView(
          details: data,
          type: "a",
        ),
        routeName: Routes.productdetailsView,
        transitionStyle: Transition.rightToLeft);
    refreshProducts();
    notifyListeners();
  }

  void allChats() {
    _navigationService.navigateWithTransition(const AllchatView(),
        routeName: Routes.allchatView, transitionStyle: Transition.rightToLeft);
  }
}
