import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../../app/app.locator.dart';
import '../../../../services/shareprefs_service.dart';
import '../../../common/apihelper/apihelper.dart';

class ChatingViewViewModel extends BaseViewModel {
  final sharedpref = locator<ShareprefsService>();
  final _navigationService = locator<NavigationService>();
  TextEditingController chat = TextEditingController();

  // Cached message THREAD future (created once per id, refreshed after sends).
  Future<Map>? _threadF;
  Future<Map> threadFuture(String id) => _threadF ??= ApiHelper.allChatByid(id);
  void refreshThread(String id) {
    _threadF = ApiHelper.allChatByid(id);
    notifyListeners();
  }

  // ---- incoming messages -------------------------------------------------
  // There is no websocket in this stack, and the thread future was only ever
  // rebuilt when the *local* user sent something — so a message from the other
  // party never appeared until the screen was closed and reopened. Poll for it.
  Timer? _poll;
  int _lastCount = -1;

  void startPolling(String id) {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _pollOnce(id));
  }

  Future<void> _pollOnce(String id) async {
    final fresh = await ApiHelper.allChatByid(id);
    // ApiHelper swallows failures and yields {} — treat that as "no data this
    // tick", NOT as "the thread was emptied". Otherwise one dropped request
    // would blank the conversation on screen.
    if (fresh.isEmpty || fresh['c'] is! List) return;

    final count = (fresh['c'] as List).length;
    if (count == _lastCount) return; // nothing new — don't rebuild and flicker
    _lastCount = count;
    // Hand the FutureBuilder an already-resolved future so it swaps straight
    // to the new messages instead of dropping back to its loading state.
    _threadF = Future.value(fresh);
    notifyListeners();
  }

  void stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }

  // Cached LOOKUP for the header title name (static for the screen's life).
  Future<Map>? _headerNameF;
  Future<Map> headerNameFuture(String uid) =>
      _headerNameF ??= ApiHelper.findOne(uid: uid);

  // Cached LOOKUP for per-message sender names, keyed by sender uid.
  final Map<String, Future<Map>> _senderNameCache = {};
  Future<Map> senderNameFuture(String uid) =>
      _senderNameCache[uid] ??= ApiHelper.findOne(uid: uid);

  // Back button: pop to whoever opened this chat thread — the chat list, or a
  // car/product detail's "chat with seller". Previously this force-navigated to
  // AllchatView, which was wrong when the chat was opened from a detail page.
  void toAllChatView() {
    _navigationService.back();
  }
}