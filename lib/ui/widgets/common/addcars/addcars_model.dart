import 'dart:convert';

import 'package:carify/ui/common/apihelper/cloudinaryhelper.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:stacked/stacked.dart';

import '../../../../app/app.locator.dart';
import '../../../../services/shareprefs_service.dart';
import '../../../common/apihelper/apihelper.dart';
import '../../../common/customwidget/snakbar_helper.dart';

class AddcarsModel extends BaseViewModel {
  final sharedpref = locator<ShareprefsService>();

  TextEditingController title = TextEditingController();
  TextEditingController des = TextEditingController();
  TextEditingController price = TextEditingController();
  TextEditingController km = TextEditingController();

  /// Selected image files. [XFile] works on web, mobile, and desktop.
  List<XFile>? images = [];

  /// Data-URL previews matching [images] one-for-one.
  List<String>? imageUrls = [];

  Future<void> pickImages() async {
    final picker = ImagePicker();
    final picked = await picker.pickMultiImage(imageQuality: 85);
    if (picked.isEmpty) return;
    images = picked;
    final urls = <String>[];
    for (final file in picked) {
      final bytes = await file.readAsBytes();
      urls.add(
          'data:${_mimeFromName(file.name)};base64,${base64Encode(bytes)}');
    }
    imageUrls = urls;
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

  Future<void> adddetails(BuildContext context) async {
    if (title.text.isEmpty) {
      show_snackbar(context, "Enter Title", Colors.red);
    } else if (images!.isEmpty) {
      show_snackbar(context, "Select Image", Colors.red);
    } else if (km.text.isEmpty) {
      show_snackbar(context, "Enter Mileage", Colors.red);
    } else if (price.text.isEmpty) {
      show_snackbar(context, "Enter Price", Colors.red);
    } else if (des.text.isEmpty) {
      show_snackbar(context, "Enter Description", Colors.red);
    } else {
      displayProgress(context);
      List<String> uploadedUrls = await Future.wait(
        images!
            .map((image) => CloudinaryHelper.uploadFileToCloudinary(image))
            .toList(),
      );
      if (!context.mounted) return;
      // Owner uid is read from the Firebase ID token server-side.
      await ApiHelper.registerCar(
          title.text,
          des.text,
          uploadedUrls,
          price.text,
          km.text,
          acity,
          ayear,
          abrand,
          aregistered,
          acolor,
          aenginetype,
          aenginecapacity,
          atransmission,
          aassemble,
          context);
      if (!context.mounted) return;
      hideProgress(context);
      Navigator.pop(context);
    }
  }

  String acity = "Lahore";
  String ayear = "2024";
  String abrand = "BMW";
  String aregistered = "Registered";
  String acolor = "Black";
  String aenginetype = "Petrol";
  String aenginecapacity = "1000cc";
  String atransmission = "Automatic";
  String aassemble = "New";

  List<String> city = ["Lahore", "Karachi", "Multan", "Islamabad"];
  List<String> years = [
    "2024",
    "2023",
    "2022",
    "2021",
    "2020",
    "2019",
    "2018",
    "2017",
    "2016",
    "2015",
    "2014",
    "2013",
    "2012",
    "2011",
    "2010",
    "2009",
    "2008",
    "2007",
    "2006",
    "2005",
    "2004",
    "2003",
    "2002",
    "2001",
    "2000"
  ];
  List<String> brand = [
    "BMW",
    "Honda",
    "Toyota",
    "Nissan",
    "Mercedes",
    "Ferrari",
    "Audi",
    "Benz",
    "Lamborghini",
  ];
  List<String> registered = ["Registered", "Unregistered"];
  List<String> color = ["Black", "White", "Red", "Blue"];
  List<String> enginetype = ["Petrol", "Diesel", "CNG"];
  List<String> enginecapacity = ["1000cc", "1500cc", "2000cc"];
  List<String> transmission = ["Automatic", "Manual"];
  List<String> assemble = ["New", "Used", "Imported"];
}
