import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/shareprefs_service.dart';
import '../../common/apihelper/apihelper.dart';
import '../chat/chattingview/chattingview_view.dart';
import '../home/home_view.dart';

class ProductdetailsViewModel extends BaseViewModel {
  final sharedpref = locator<ShareprefsService>();
  final _navigationService = locator<NavigationService>();

  Future<Map>? _ownerF;
  Future<Map> ownerFuture(dynamic uid) => _ownerF ??= ApiHelper.findOne(uid: uid);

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

  Future<bool> deleteProduct(String id) async {
    final ok = await ApiHelper.deleteProduct(id);
    notifyListeners();
    return ok;
  }

  Future<bool> markProductSold(String id) async {
    final ok = await ApiHelper.statusChangeProduct(id, "sold");
    notifyListeners();
    return ok;
  }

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
}
