import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../../app/app.locator.dart';
import '../../../../app/app.router.dart';
import '../../../../services/shareprefs_service.dart';
import '../../../common/apihelper/apihelper.dart';
import '../chattingview/chattingview_view.dart';

class AllchatViewModel extends BaseViewModel {
  final _navigationService = locator<NavigationService>();
  final sharedpref = locator<ShareprefsService>();

  // Cache the caller's chat list so the future is created once, not on every
  // rebuild. Refresh explicitly after a chat is opened/created.
  Future<List>? _allChatsF;
  Future<List> get allChatsFuture => _allChatsF ??= ApiHelper.allChatBydid();
  void refreshAllChats() {
    _allChatsF = ApiHelper.allChatBydid();
    notifyListeners();
  }

  // Cache the other-party name lookups, keyed by uid, so each item's findOne
  // future is created once instead of on every rebuild. Static for the screen's
  // life — no refresh.
  final Map<String, Future<Map>> _findOneCache = {};
  Future<Map> findOneFuture(String uid) =>
      _findOneCache[uid] ??= ApiHelper.findOne(uid: uid);

  // Back button: pop to whoever opened the chat list — AdminView,
  // ShopkeeperView, or HomeView. Previously this force-navigated to the buyer
  // HomeView, which sent admins and sellers to the wrong screen on return.
  void toHomeView() {
    _navigationService.back();
  }

  Future<void> toChatingViewView(String idd, String did) async {
    await _navigationService.navigateWithTransition(
        ChatingViewView(
          id: idd,
          did: did,
        ),
        routeName: Routes.chatingViewView,
        transitionStyle: Transition.rightToLeft);
    // Returning from a chat may have created/updated it; keep the list current.
    refreshAllChats();
  }
}
