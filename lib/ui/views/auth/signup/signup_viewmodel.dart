import 'dart:convert';

import 'package:carify/ui/common/apihelper/cloudinaryhelper.dart';
import 'package:email_validator/email_validator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../../app/app.locator.dart';
import '../../../../app/app.router.dart';
import '../../../common/apihelper/apihelper.dart';
import '../../../common/app_colors.dart';
import '../../../common/customwidget/button_helper.dart';
import '../../../common/customwidget/snakbar_helper.dart';
import '../../../common/customwidget/text_helper.dart';
import '../../../common/ui_helpers.dart';

class SignupViewModel extends BaseViewModel {
  final _navigationService = locator<NavigationService>();

  TextEditingController email = TextEditingController();
  TextEditingController pass = TextEditingController();
  TextEditingController conpass = TextEditingController();
  TextEditingController name = TextEditingController();
  TextEditingController number = TextEditingController();

  /// Selected profile image. Stored as [XFile] so we can read bytes for both
  /// upload (Cloudinary) and preview (data URL) without touching dart:html.
  XFile? image;

  /// Data URL used by `Image.network(viewModel.imageUrl!)` to preview the
  /// selected image before it is uploaded.
  String? imageUrl;

  Future<void> pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null) return;
    image = picked;
    final bytes = await picked.readAsBytes();
    imageUrl = 'data:${_mimeFromName(picked.name)};base64,${base64Encode(bytes)}';
    notifyListeners();
  }

  String _mimeFromName(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.bmp')) return 'image/bmp';
    return 'image/jpeg';
  }

  String type = "";

  Future<void> signup(BuildContext context) async {
    if (name.text.isEmpty) {
      show_snackbar(context, "Enter your name", Colors.red);
    } else if (number.text.isEmpty) {
      show_snackbar(context, "Enter your number", Colors.red);
    } else if (email.text.isEmpty) {
      show_snackbar(context, "Email is required", Colors.red);
    } else if (pass.text.isEmpty) {
      show_snackbar(context, "Password cannot be empty", Colors.red);
    } else if (conpass.text.isEmpty) {
      show_snackbar(context, "Enter password again", Colors.red);
    } else if (pass.text != conpass.text) {
      show_snackbar(context, "Password do not match", Colors.red);
    } else if (!EmailValidator.validate(email.text)) {
      show_snackbar(context, "Enter correct email", Colors.red);
    } else if (image == null) {
      show_snackbar(context, "Select Image", Colors.red);
    } else if (number.text.length != 11) {
      show_snackbar(context, "Enter correct number", Colors.red);
    } else if (type == '') {
      show_snackbar(context, "Choose your role", Colors.red);
    } else {
      UserCredential? userCredential;
      try {
        displayProgress(context);

        // 1. Create user in Firebase (this is the identity source of truth).
        userCredential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
                email: email.text.trim(), password: pass.text.trim());

        // 2. Send the email-verification link.
        await userCredential.user!.sendEmailVerification();

        // 3. Upload profile image to Cloudinary.
        final url = await CloudinaryHelper.uploadFileToCloudinary(image!);

        if (!context.mounted) return;

        // 4. Create Mongo profile, authenticated with the brand-new ID token.
        //    Server reads uid + email from the token, so we only send display
        //    fields here.
        final ok = await ApiHelper.registration(
            name.text, number.text, url, type, context);

        if (!context.mounted) return;
        hideProgress(context);

        if (!ok) {
          // Roll back the Firebase user so the email can be re-registered.
          // Without this we'd leave a zombie auth record that blocks signup
          // forever with "email-already-in-use".
          try {
            await userCredential.user?.delete();
          } catch (e) {
            debugPrint('rollback Firebase user failed: $e');
          }
          return;
        }

        clearData();
        showCustomDialog(context);
      } on FirebaseAuthException catch (e) {
        if (!context.mounted) return;
        hideProgress(context);
        if (e.code == 'weak-password') {
          show_snackbar(
              context, 'The password provided is too weak', Colors.red);
        } else if (e.code == 'email-already-in-use') {
          show_snackbar(context, 'The account already exists for that email.',
              Colors.red);
        } else {
          show_snackbar(context, "Try again later", Colors.red);
        }
      } catch (e) {
        debugPrint('signup unexpected error: $e');
        // Roll back Firebase user if we got past Firebase but tripped later.
        try {
          await userCredential?.user?.delete();
        } catch (_) {}
        if (!context.mounted) return;
        hideProgress(context);
        show_snackbar(context, "Try again later", Colors.red);
      }
    }
  }

  void clearData() {
    name.clear();
    number.clear();
    email.clear();
    pass.clear();
    conpass.clear();
  }

  void showCustomDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: appbarBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: customBlueColor,
              width: 1.2,
            ),
          ),
          title: text_helper(
            color: customBlueColor,
            data: "Registration Successful!",
            fontWeight: FontWeight.bold,
            size: getResponsiveMediumLargeFontSize(context),
          ),
          content: text_helper(data: "Verify your email and login"),
          actions: [
            button_helper(
                onPress: () => login(), child: text_helper(data: "Done"))
          ],
        );
      },
    );
  }

  void login() {
    _navigationService.clearStackAndShow(Routes.loginView);
  }
}
