import 'package:carify/ui/views/cardetails/cardetails_view.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/shareprefs_service.dart';
import '../../common/apihelper/apihelper.dart';
import '../cart/cart_view.dart';
import '../chat/allchat/allchat_view.dart';
import '../orders/orders_view.dart';
import '../productdetails/productdetails_view.dart';

class HomeViewModel extends FutureViewModel<List<dynamic>> {
  final _navigationService = locator<NavigationService>();
  final sharedpref = locator<ShareprefsService>();

  String type = 'Cars';

  // Cached futures so each FutureBuilder creates its future ONCE instead of
  // refetching on every rebuild.
  Future<List>? _remindersF;
  Future<List> get remindersFuture => _remindersF ??= ApiHelper.allReminder();
  void refreshReminders() {
    _remindersF = ApiHelper.allReminder();
    notifyListeners();
  }

  // One cached future shared by both the browse grid and the My Cars dialog.
  // Cars ARE mutated in this file (add/delete), so a refresh method resets the
  // cache and rebuilds after those mutations.
  Future<List>? _carsF;
  Future<List> get carsFuture => _carsF ??= ApiHelper.allCar();
  void refreshCars() {
    _carsF = ApiHelper.allCar();
    notifyListeners();
  }

  // Cached browse future. Products can be deleted in this file, so a refresh
  // method resets the cache and rebuilds after that mutation.
  Future<List>? _productsF;
  Future<List> get productsFuture => _productsF ??= ApiHelper.allProducts();
  void refreshProducts() {
    _productsF = ApiHelper.allProducts();
    notifyListeners();
  }

  void logout() {
    _navigationService.clearStackAndShow(Routes.loginView);
  }

  void toCartView() {
    _navigationService.navigateWithTransition(
      CartView(),
      routeName: Routes.cartView,
      transitionStyle: Transition.leftToRight,
    );
  }

  void allChats() {
    _navigationService.navigateWithTransition(const AllchatView(),
        routeName: Routes.allchatView, transitionStyle: Transition.rightToLeft);
  }

  void carDetails(Map data) async {
    await _navigationService.navigateWithTransition(
      CardetailsView(
        details: data,
        type: "u",
      ),
      routeName: Routes.cardetailsView,
      transitionStyle: Transition.rightToLeft,
    );
    // The car may have been marked sold / deleted in the detail view, so
    // refetch the cars list on return (the inline future used to do this via
    // the rebuild; with a cached future we must refresh explicitly).
    refreshCars();
    notifyListeners();
  }

  Future<void> productDetails(Map data) async {
    await _navigationService.navigateWithTransition(
      ProductdetailsView(
        details: data,
        type: "u",
      ),
      routeName: Routes.productdetailsView,
      transitionStyle: Transition.rightToLeft,
    );
    // Same: a product may have been deleted/changed in the detail view.
    refreshProducts();
    notifyListeners();
  }

  void orders() {
    _navigationService.navigateWithTransition(
      OrdersView(),
      routeName: Routes.ordersView,
      transitionStyle: Transition.leftToRight,
    );
  }

  @override
  Future<List> futureToRun() async {
    // Stacked's FutureViewModel calls this on init. We don't actually use the
    // future-loaded data here — every widget fetches its own data via
    // ApiHelper FutureBuilders. Return empty so the viewmodel transitions
    // cleanly to `dataReady: true` instead of an error state (the latter was
    // causing a boot-time `UnimplementedError` that surfaced in DevTools and
    // disrupted child widgets' build cycles, e.g. ListView scroll).
    return const [];
  }
}