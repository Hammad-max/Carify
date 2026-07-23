import 'package:flutter/cupertino.dart';
import 'package:stacked/stacked.dart';

import '../../../../app/app.locator.dart';
import '../../../../services/shareprefs_service.dart';
import '../../../common/apihelper/apihelper.dart';

class ChatoverModel extends BaseViewModel {
  final sharedpref = locator<ShareprefsService>();

  TextEditingController chat = TextEditingController();

  Future<Map>? _chatF;
  Future<Map> chatFuture(String id) => _chatF ??= ApiHelper.allChatByid(id);

  void refreshChat(String id) {
    _chatF = ApiHelper.allChatByid(id);
    notifyListeners();
  }

  // Cached per-sender name lookup (static for the screen's life) so each
  // message row doesn't refetch the sender's name on every rebuild. Keyed by
  // sender uid.
  final Map<String, Future<Map>> _senderNameCache = {};
  Future<Map> senderNameFuture(String? uid) =>
      _senderNameCache[uid ?? ''] ??= ApiHelper.findOne(uid: uid);
}
