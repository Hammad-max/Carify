import 'package:flutter/cupertino.dart';
import 'package:stacked/stacked.dart';

import '../../../common/apihelper/apihelper.dart';
import '../../../common/customwidget/snakbar_helper.dart';

class AddremainderModel extends BaseViewModel {
  TextEditingController title = TextEditingController();
  TextEditingController des = TextEditingController();
  TextEditingController freq = TextEditingController();
  TextEditingController date = TextEditingController();

  Future<void> addDetails(BuildContext context) async {
    if (title.text.isEmpty) {
      show_snackbar(context, "Enter Title");
    } else if (des.text.isEmpty) {
      show_snackbar(context, "Enter Description");
    } else if (freq.text.isEmpty) {
      show_snackbar(context, "Enter Frequency in Days");
    } else if (date.text.isEmpty) {
      show_snackbar(context, "Enter Date");
    } else {
      displayProgress(context);
      // Owner uid is read from the Firebase ID token server-side; never sent.
      await ApiHelper.registerReminder(
          title.text, des.text, date.text, freq.text, context);
      if (!context.mounted) return;
      hideProgress(context);
      Navigator.pop(context);
    }
  }
}
