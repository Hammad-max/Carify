import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/shareprefs_service.dart';
import '../../common/apihelper/apihelper.dart';
import '../cart/cart_view.dart';
import '../chat/chattingview/chattingview_view.dart';
import '../home/home_view.dart';

class CardetailsViewModel extends BaseViewModel {
  final _navigationService = locator<NavigationService>();
  final sharedpref = locator<ShareprefsService>();

  /// Opens (or reuses) a chat between the current user and the ad owner.
  /// The server reads the caller's uid from the auth token, so we only
  /// pass the other party's uid (`ownerUid`).
  Future<void> chat(String ownerUid) async {
    final c = await ApiHelper.registerChat(ownerUid);
    if (c['status'] == true) {
      _navigationService.navigateWithTransition(
          ChatingViewView(
            id: c['message'].toString(),
            did: c['did'].toString(),
          ),
          routeName: Routes.chatingViewView,
          transitionStyle: Transition.rightToLeft);
    }
  }

  Future<bool> deleteCar(String id) async {
    final ok = await ApiHelper.deleteCar(id);
    notifyListeners();
    return ok;
  }

  Future<bool> markCarSold(String id) async {
    final ok = await ApiHelper.statusChange(id, "sold");
    notifyListeners();
    return ok;
  }

  /// Ownership compares Firebase UIDs (what the backend now stores in `uid`).
  bool isOwner(String? ownerUid) {
    final me = sharedpref.readString("firebaseUid");
    if (me.isEmpty || me == "null") return false;
    return ownerUid != null && ownerUid == me;
  }

  void toHomeView() {
    _navigationService.replaceWithTransition(
      HomeView(),
      routeName: Routes.homeView,
      transitionStyle: Transition.leftToRight,
    );
  }

  void toCartView() {
    _navigationService.replaceWithTransition(
      CartView(),
      routeName: Routes.cartView,
      transitionStyle: Transition.leftToRight,
    );
  }
}
