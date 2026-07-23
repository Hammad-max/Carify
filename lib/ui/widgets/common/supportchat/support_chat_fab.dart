import 'package:flutter/material.dart';

import '../../../common/apihelper/apihelper.dart';
import '../../../common/ui_helpers.dart';
import '../chatover/chatover.dart';

/// The admin account that buyer/seller "Admin Support" chats are routed to.
///
/// IMPORTANT: this MUST be a real account that has a Mongo profile, so the chat
/// is keyed by a genuine Firebase UID. The previous value (`admin@admin.com`)
/// had no profile, so `/findone` returned nothing and the chat was created with
/// `did` set to the literal email string — which no admin account could ever
/// match via `/allchatbydid`, so support messages were unreachable. The
/// canonical demo admin `admin@carify.com` always has a profile (auto-created
/// on its first sign-in), so the admin can actually see and reply to the chat.
const String kSupportAdminEmail = 'admin@carify.com';

/// Floating "chat with Admin" button + bottom-right overlay panel, shared by the
/// buyer (home) and seller (shopkeeper) views so both can reach admin support.
/// Each screen just drops in `floatingActionButton: const SupportChatFab()`.
class SupportChatFab extends StatefulWidget {
  const SupportChatFab({super.key});

  @override
  State<SupportChatFab> createState() => _SupportChatFabState();
}

class _SupportChatFabState extends State<SupportChatFab> {
  OverlayEntry? _overlayEntry;
  bool _opening = false;

  @override
  void dispose() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_overlayEntry != null) {
      _close();
      return;
    }
    if (_opening) return;
    setState(() => _opening = true);
    try {
      // Resolve the admin's firebaseUid so the chat is keyed by uid (not email),
      // then create/reuse the 1:1 support chat with that admin.
      final admin = await ApiHelper.findOne(email: kSupportAdminEmail);
      final adminUid = (admin['firebaseUid'] ?? kSupportAdminEmail).toString();
      final c = await ApiHelper.registerChat(adminUid);
      if (!mounted) return;
      if (c['status'] == true) {
        _show(c['message'].toString(), c['did'].toString());
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  void _close() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (mounted) setState(() {});
  }

  void _show(String id, String did) {
    final overlay = Overlay.of(context);
    _overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        bottom: screenHeightFraction(context, dividedBy: 50),
        right: screenWidthFraction(context, dividedBy: 100),
        child: Material(
          color: Colors.transparent,
          child: Container(
            // A readable panel on both mobile and desktop. The old inline
            // version used `screenWidth / 30` on mobile — a tiny, unusable box.
            width: screenWidth(context) < 800
                ? screenWidthFraction(context, dividedBy: 1.4)
                : screenWidthFraction(context, dividedBy: 4),
            height: screenWidth(context) < 800
                ? screenHeightFraction(context, dividedBy: 1.6)
                : screenHeightFraction(context, dividedBy: 1.25),
            decoration: BoxDecoration(
              color: const Color(0xFF0A0F25),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
              border: Border.all(
                color: const Color(0xFF00CCFF).withValues(alpha: 0.5),
                width: 1.5,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Column(
                children: [
                  Container(
                    height: screenWidth(context) < 800
                        ? screenHeightFraction(context, dividedBy: 14)
                        : screenHeightFraction(context, dividedBy: 13),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00CCFF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: screenWidthFraction(context, dividedBy: 80),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.support_agent,
                            color: Color(0xFF0A0F25)),
                        const SizedBox(width: 8),
                        Text(
                          'Admin Support',
                          style: TextStyle(
                            color: const Color(0xFF0A0F25),
                            fontWeight: FontWeight.bold,
                            fontSize: getResponsiveMediumFontSize(context),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          color: const Color(0xFF0A0F25),
                          onPressed: _close,
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: ChatOver(id: id, did: did)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(_overlayEntry!);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      shape: const CircleBorder(),
      backgroundColor: const Color(0xFF00CCFF),
      tooltip: 'Chat with Admin',
      onPressed: _opening ? null : _toggle,
      child: _opening
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white),
            )
          : Icon(_overlayEntry != null
              ? Icons.close_rounded
              : Icons.support_agent,
              color: Colors.white),
    );
  }
}
