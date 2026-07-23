import 'dart:async';

import 'package:carify/ui/views/auth/signup/signup_view.dart';
import 'package:email_validator/email_validator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../../app/app.locator.dart';
import '../../../../app/app.router.dart';
import '../../../../services/fire_service.dart';
import '../../../../services/shareprefs_service.dart';
import '../../../common/apihelper/apihelper.dart';
import '../../../common/app_colors.dart' as app_colors;
import '../../../common/customwidget/snakbar_helper.dart';

/// Demo / seed accounts that skip the email-verification gate so a fresh
/// deployment is usable without anyone touching the Firebase console. These are
/// the hardcoded admin plus the seeded buyer/seller test accounts whose
/// Firebase emails can't be marked verified without the Admin SDK. Email
/// verification here is a UX choice, NOT a security boundary — the server
/// accepts the token regardless (see `server apis/middleware/auth.js`), so this
/// only affects which accounts the login form lets through unverified. Every
/// other account must still verify. Keep in lock-step with the backend seed
/// script and the server's `ADMIN_EMAILS` default.
const _kVerificationBypassEmails = <String>{
  'admin@carify.com',
  'admin@admin.com', // secondary built-in admin (server ADMIN_EMAILS default)
  'buyer@carify.com',
  'seller@carify.com',
};

class LoginViewModel extends BaseViewModel {
  final _navigationService = locator<NavigationService>();
  final _firebase = locator<FireService>();
  final _sharedpref = locator<ShareprefsService>();

  TextEditingController email = TextEditingController();
  TextEditingController password = TextEditingController();

  Future<void> login(BuildContext context) async {
    if (email.text.isEmpty) {
      show_snackbar(context, "Email is required", app_colors.red);
      return;
    }
    if (password.text.isEmpty) {
      show_snackbar(context, "Password cannot be empty", app_colors.red);
      return;
    }
    if (!EmailValidator.validate(email.text)) {
      show_snackbar(context, "Enter correct email", app_colors.red);
      return;
    }

    try {
      displayProgress(context);

      // Firebase is the single source of truth for credentials.
      // Timeout so a stalled auth request on a flaky network can't hang here.
      final credential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
            email: email.text.trim(),
            password: password.text.trim(),
          )
          .timeout(const Duration(seconds: 20));

      if (!context.mounted) return;

      // Enforce email verification UI-side. The server permits the token
      // regardless — verification is a UX choice, not a security boundary.
      // The hardcoded `_kAdminBypassEmail` is the only account allowed
      // through unverified; every other user must verify.
      final signedInEmail =
          (credential.user?.email ?? '').toLowerCase().trim();
      final isVerifyBypass =
          _kVerificationBypassEmails.contains(signedInEmail);
      if (!isVerifyBypass &&
          !(credential.user?.emailVerified ?? false)) {
        hideProgress(context);
        show_snackbar(
            context, "Please verify your email before login", app_colors.red);
        return;
      }

      // Fetch the profile (Mongo) using the brand-new ID token.
      // ApiHelper.me throws ProfileMissingException on 404 and ApiException
      // on every other failure so the user sees the right error.
      Map? profile;
      try {
        profile = await ApiHelper.me();
      } on ProfileMissingException {
        if (!context.mounted) return;
        hideProgress(context);
        show_snackbar(
            context, "Profile missing — please sign up first", app_colors.red);
        return;
      } on ApiException catch (e) {
        if (!context.mounted) return;
        hideProgress(context);
        show_snackbar(
            context,
            "Server unreachable — please try again. ($e)",
            app_colors.red);
        return;
      }

      if (!context.mounted) return;
      hideProgress(context);

      if (profile == null) {
        // Defensive: /me returned 200 with null data (shouldn't happen).
        show_snackbar(context, "Profile missing — please sign up first",
            app_colors.red);
        return;
      }

      // Persist enough for offline UI rendering. The current Firebase user is
      // the source of truth for `uid` going forward, but caching it here lets
      // synchronous widgets read it without awaiting getIdToken().
      _sharedpref.setString('firebaseUid', credential.user!.uid);
      _sharedpref.setString('email', (profile['email'] ?? '').toString());
      _sharedpref.setString('name', (profile['name'] ?? '').toString());
      _sharedpref.setString('number', (profile['number'] ?? '').toString());
      _sharedpref.setString('img', (profile['img'] ?? '').toString());
      _sharedpref.setString('type', (profile['type'] ?? '').toString());
      _sharedpref.setString('auth', 'true');

      // Route on role. Admin is decided by the server (allow-list of emails
      // or Firebase custom claim) and surfaced as profile['admin'] / type.
      //
      // Use `clearStackAndShow` only — pairing it with a follow-up
      // `replaceWithTransition` was racing CanvasKit's renderer and leaving
      // the login form mounted on top of the new route (visible login form,
      // URL already updated to /home-view). One navigation call, one widget
      // tree.
      final type = profile['type']?.toString();
      final isAdmin = profile['admin'] == true || type == 'admin';
      if (isAdmin) {
        _navigationService.clearStackAndShow(Routes.adminView);
      } else if (type == 'Seller Type') {
        _navigationService.clearStackAndShow(Routes.shopkeeperView);
      } else {
        _navigationService.clearStackAndShow(Routes.homeView);
      }
    } on FirebaseAuthException catch (e) {
      if (!context.mounted) return;
      hideProgress(context);
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        show_snackbar(context, 'The password provided is wrong', app_colors.red);
      } else if (e.code == 'user-not-found') {
        show_snackbar(context, 'No user found for that email', app_colors.red);
      } else {
        show_snackbar(context, "Try again later", app_colors.red);
      }
    } catch (e) {
      // Catch-all so an unexpected error — or a TimeoutException from a
      // stalled request — never leaves the progress spinner stuck. This is
      // the bug that made login hang indefinitely on slow mobile networks.
      if (!context.mounted) return;
      hideProgress(context);
      show_snackbar(
          context, "Login timed out — please try again", app_colors.red);
    }
  }

  void singup() {
    _navigationService.navigateWithTransition(const SignupView(),
        routeName: Routes.signupView, transitionStyle: Transition.rightToLeft);
  }

  Future<void> forgetpassword(BuildContext context) async {
    if (email.text.isEmpty) {
      show_snackbar(context, "Fill Email For Password Reset", app_colors.red);
      return;
    }
    if (!EmailValidator.validate(email.text)) {
      show_snackbar(context, "Enter correct email", app_colors.red);
      return;
    }
    try {
      await _firebase.auth.sendPasswordResetEmail(email: email.text);
      if (!context.mounted) return;
      show_snackbar(context, "Forget Password Mail has been send",
          const Color(0xFF00CCFF));
    } on FirebaseAuthException catch (e) {
      if (!context.mounted) return;
      show_snackbar(
          context, e.message ?? 'Could not send reset email', app_colors.red);
    }
  }
}
