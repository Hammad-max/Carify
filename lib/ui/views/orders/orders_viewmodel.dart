import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/shareprefs_service.dart';
import '../../common/apihelper/apihelper.dart';
import '../home/home_view.dart';

class OrdersViewModel extends BaseViewModel {
  final _navigationService = locator<NavigationService>();
  final sharedpref = locator<ShareprefsService>();
  String type = 'My Order';

  Future<List>? _cartF;
  Future<List> get cartFuture => _cartF ??= ApiHelper.allcart();
  void refreshCart() {
    _cartF = ApiHelper.allcart();
    notifyListeners();
  }

  void toHomeView() {
    _navigationService.replaceWithTransition(
      HomeView(),
      routeName: Routes.homeView,
      transitionStyle: Transition.leftToRight,
    );
  }
}
