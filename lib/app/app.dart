import 'package:carify/ui/bottom_sheets/notice/notice_sheet.dart';
import 'package:carify/ui/dialogs/info_alert/info_alert_dialog.dart';
import 'package:carify/ui/views/home/home_view.dart';
import 'package:stacked/stacked_annotations.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:carify/services/shareprefs_service.dart';
import 'package:carify/ui/views/auth/login/login_view.dart';
import 'package:carify/ui/views/auth/signup/signup_view.dart';
import 'package:carify/services/fire_service.dart';
import 'package:carify/ui/views/admins/admin/admin_view.dart';
import 'package:carify/ui/views/shopkeeper/shopkeeper_view.dart';
import 'package:carify/ui/views/about/about_view.dart';
import 'package:carify/ui/views/cardetails/cardetails_view.dart';
import 'package:carify/ui/views/productdetails/productdetails_view.dart';
import 'package:carify/ui/views/cart/cart_view.dart';
import 'package:carify/ui/views/orders/orders_view.dart';
import 'package:carify/ui/views/chat/allchat/allchat_view.dart';
import 'package:carify/ui/views/chat/chattingview/chattingview_view.dart';
// @stacked-import

@StackedApp(
  routes: [
    MaterialRoute(page: HomeView),
    MaterialRoute(page: LoginView),
    MaterialRoute(page: SignupView),
    MaterialRoute(page: AdminView),
    MaterialRoute(page: ShopkeeperView),
    MaterialRoute(page: AboutView),
    MaterialRoute(page: CardetailsView),
    MaterialRoute(page: ProductdetailsView),
    MaterialRoute(page: CartView),
    MaterialRoute(page: OrdersView),
    MaterialRoute(page: AllchatView),
    MaterialRoute(page: ChatingViewView),
// @stacked-route
  ],
  dependencies: [
    LazySingleton(classType: BottomSheetService),
    LazySingleton(classType: DialogService),
    LazySingleton(classType: NavigationService),
    LazySingleton(classType: ShareprefsService),
    LazySingleton(classType: FireService),
// @stacked-service
  ],
  bottomsheets: [
    StackedBottomsheet(classType: NoticeSheet),
    // @stacked-bottom-sheet
  ],
  dialogs: [
    StackedDialog(classType: InfoAlertDialog),
    // @stacked-dialog
  ],
)
class App {}
