import 'package:cached_network_image/cached_network_image.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:stacked/stacked.dart';

import '../../common/apihelper/apihelper.dart';
import '../../common/app_colors.dart';
import '../../common/customwidget/button_helper.dart';
import '../../common/customwidget/snakbar_helper.dart';
import '../../common/customwidget/text_helper.dart';
import '../../common/ui_helpers.dart';
import '../../widgets/common/btn/btn.dart';
import 'cardetails_viewmodel.dart';

class CardetailsView extends StackedView<CardetailsViewModel> {
  const CardetailsView({super.key, required this.details, this.type = "u"});
  final Map details;
  final String type;

  @override
  Widget builder(
    BuildContext context,
    CardetailsViewModel viewModel,
    Widget? child,
  ) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Column(
              children: [
                Container(
                  height: screenHeight(context) * 0.16,
                  width: screenWidth(context),
                  padding: const EdgeInsets.fromLTRB(15, 15, 15, 15),
                  decoration: const BoxDecoration(color: Color(0xFF0A0F25)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                        height: screenHeight(context),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Btn(
                          buttonId: '8',
                          icon: Icon(Icons.arrow_back_rounded),
                          function: () => viewModel.toHomeView(),
                        ),
                      ),
                      horizontalSpaceMedium(context),
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset(
                              "assets/logo.png",
                              width: 100,
                              height: 100,
                            ),
                          ),
                        ],
                      ),
                      horizontalSpaceMedium(context),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(2, 2, 2, 10),
                          height: screenHeight(context),
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Center(
                            child: text_helper(
                              fontFamily: "Saira-BlackItalic",
                              data: "Car Details",
                              size: 33,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // The gradient accent stripe
                Container(
                  height: 2, // 2px tall
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xFF0066FF),
                        Color(0xFF00CCFF),
                      ],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                  ),
                ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(40.0),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 30, vertical: 20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: Colors.white24,
                      border: Border.all(
                        color: Color(0xFF00CCFF), // Aqua border
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.start,
                            children: [
                              text_helper(
                                data: "Images",
                                fontWeight: FontWeight.bold,
                                size: 30,
                              ),
                              verticalSpaceSmall(context),
                              CarouselSlider(
                                options: CarouselOptions(
                                  height: screenHeightCustom(
                                      context, 0.43), // Height of the carousel
                                  autoPlay: true, // Auto-slide
                                  enableInfiniteScroll:
                                      true, // Infinite scrolling
                                ),
                                items: details['img'].map<Widget>((url) {
                                  return InkWell(
                                    onTap: () {
                                      showDialog(
                                        context: context,
                                        builder: (BuildContext context) {
                                          return Dialog(
                                              child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(30),
                                            child: CachedNetworkImage(
                                              imageUrl: url,
                                              placeholder: (context, url) =>
                                                  const Center(
                                                      child:
                                                          CircularProgressIndicator()),
                                              errorWidget:
                                                  (context, url, error) =>
                                                      const Icon(Icons.error),
                                              fit: BoxFit.cover,
                                            ),
                                          ));
                                        },
                                      );
                                    },
                                    child: Container(
                                      width: MediaQuery.of(context).size.width,
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 5.0),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(30),
                                        child: CachedNetworkImage(
                                          imageUrl: url,
                                          placeholder: (context, url) =>
                                              const Center(
                                                  child:
                                                      CircularProgressIndicator()),
                                          errorWidget: (context, url, error) =>
                                              const Icon(Icons.error),
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              verticalSpaceSmall(context),
                              Container(
                                width: screenWidth(context),
                                padding: const EdgeInsets.all(15),
                                margin: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  color: Colors.white24,
                                  border: Border.all(
                                    color:
                                        const Color(0xFF00CCFF), // Aqua border
                                    width: 1.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF00CCFF)
                                          .withValues(alpha: 0.15),
                                      // blurRadius: 10,
                                      // offset: const Offset(5, 5),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    b(details['milage'] ?? 'N/A' ' KM',
                                        Iconsax.setting, context),
                                    b(details['city'] ?? 'N/A',
                                        Iconsax.location, context),
                                    b(details['year'] ?? 'N/A',
                                        Iconsax.calendar, context),
                                  ],
                                ),
                              ),
                              verticalSpaceMedium(context),
                              Row(
                                children: [
                                  SizedBox(
                                    width: 10,
                                  ),
                                  text_helper(
                                    data: "Owner Details",
                                    fontWeight: FontWeight.bold,
                                    size: 30,
                                  ),
                                ],
                              ),
                              FutureBuilder(
                                future:
                                    ApiHelper.findOne(uid: details['uid']),
                                builder: (BuildContext context,
                                    AsyncSnapshot snapshot) {
                                  if (snapshot.hasData) {
                                    if (snapshot.data.toString() == '[]') {
                                      return const SizedBox.shrink();
                                    } else {
                                      return Column(
                                        children: [
                                          Container(
                                            width: screenWidth(context),
                                            padding: const EdgeInsets.all(10),
                                            margin: const EdgeInsets.fromLTRB(
                                                10, 5, 10, 0),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              color: Colors.white24,
                                              border: Border.all(
                                                color: const Color(
                                                    0xFF00CCFF), // Aqua border
                                                width: 1.2,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: const Color(0xFF00CCFF)
                                                      .withValues(alpha: 0.15),
                                                  // blurRadius: 10,
                                                  // offset: const Offset(5, 5),
                                                ),
                                              ],
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.start,
                                              children: [
                                                heading1(
                                                  context,
                                                  "Name",
                                                  snapshot.data['name'] ??
                                                      'N/A',
                                                ),
                                                heading1(
                                                  context,
                                                  "Number",
                                                  snapshot.data['number'] ??
                                                      'N/A',
                                                  0,
                                                ),
                                              ],
                                            ),
                                          ),
                                          verticalSpaceMassive(context),
                                          type == "u"
                                              ? (viewModel.isOwner(
                                                      details['uid']
                                                          ?.toString())
                                                  ? _ownerActions(
                                                      context, viewModel)
                                                  : Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .spaceEvenly,
                                                      children: [
                                                        button_helper(
                                                          onPress: () => viewModel
                                                              .chat(details[
                                                                          'uid']
                                                                      ?.toString() ??
                                                                  ''),
                                                          child: Row(
                                                            mainAxisAlignment:
                                                                MainAxisAlignment
                                                                    .center,
                                                            children: [
                                                              text_helper(
                                                                data: "chat",
                                                                color: white,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                                size: 12,
                                                              ),
                                                              Icon(
                                                                Icons.chat,
                                                                color: white,
                                                              )
                                                            ],
                                                          ),
                                                        ),
                                                      ],
                                                    ))
                                              : const SizedBox.shrink(),
                                        ],
                                      );
                                    }
                                  } else if (snapshot.hasError) {
                                    return const Icon(
                                      Icons.error,
                                    );
                                  } else {
                                    return displaySimpleProgress(context);
                                  }
                                },
                              ),
                              verticalSpaceMassive(context),
                              type == "a"
                                  ? Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        button_helper(
                                          onPress: () async {
                                            displayProgress(context);
                                            await ApiHelper.statusChange(
                                                details["_id"], "true");
                                            if (!context.mounted) return;
                                            hideProgress(context);
                                            Navigator.pop(context);
                                          },
                                          width: screenWidth(context),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                "APPROVE CAR ",
                                                style: TextStyle(
                                                    color: Colors.white,
                                                    fontFamily: "SourceSans3",
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14),
                                              ),
                                              Icon(
                                                Icons.done_rounded,
                                                color: Colors.white,
                                              ),
                                            ],
                                          ),
                                        ),
                                        verticalSpaceSmall(context),
                                        button_helper(
                                          color: Colors.red,
                                          borderColor: Colors.red,
                                          onPress: () async {
                                            displayProgress(context);
                                            await ApiHelper.statusChange(
                                                details["_id"], "reject");
                                            if (!context.mounted) return;
                                            hideProgress(context);
                                            Navigator.pop(context);
                                          },
                                          width: screenWidth(context),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                "REJECT CAR ",
                                                style: TextStyle(
                                                    color: Colors.white,
                                                    fontFamily: "SourceSans3",
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14),
                                              ),
                                              Icon(
                                                Icons.close_rounded,
                                                color: Colors.white,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    )
                                  : const SizedBox.shrink()
                            ],
                          ),
                        ),
                        horizontalSpaceSmall(context),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  SizedBox(
                                    width: 10,
                                  ),
                                  text_helper(
                                    data: "Car Details",
                                    fontWeight: FontWeight.bold,
                                    size: 30,
                                  ),
                                ],
                              ),
                              Container(
                                width: screenWidth(context),
                                padding: const EdgeInsets.all(10),
                                margin: const EdgeInsets.fromLTRB(10, 5, 10, 0),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  color: Colors.white24,
                                  border: Border.all(
                                    color:
                                        const Color(0xFF00CCFF), // Aqua border
                                    width: 1.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF00CCFF)
                                          .withValues(alpha: 0.15),
                                      // blurRadius: 10,
                                      // offset: const Offset(5, 5),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  children: [
                                    heading1(context, "Title",
                                        details['title'] ?? 'N/A'),
                                    heading1(context, "Description",
                                        details['des'] ?? 'N/A'),
                                    heading1(context, "Price",
                                        "PKR " '${details['price'] ?? 'N/A'}'),
                                    heading1(context, "City",
                                        details['city'] ?? 'N/A'),
                                    heading1(context, "Year",
                                        details['year'] ?? 'N/A'),
                                    heading1(context, "Brand",
                                        details['brand'] ?? 'N/A'),
                                    heading1(context, "Register",
                                        details['register'] ?? 'N/A'),
                                    heading1(context, "Color",
                                        details['color'] ?? 'N/A', 0),
                                  ],
                                ),
                              ),
                              verticalSpaceSmall(context),
                              verticalSpaceMedium(context),
                              Row(
                                children: [
                                  SizedBox(
                                    width: 10,
                                  ),
                                  text_helper(
                                    data: "Other Details",
                                    fontWeight: FontWeight.bold,
                                    size: 30,
                                  ),
                                ],
                              ),
                              Container(
                                width: screenWidth(context),
                                padding: const EdgeInsets.all(10),
                                margin: const EdgeInsets.fromLTRB(10, 5, 10, 0),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  color: Colors.white24,
                                  border: Border.all(
                                    color:
                                        const Color(0xFF00CCFF), // Aqua border
                                    width: 1.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF00CCFF)
                                          .withValues(alpha: 0.15),
                                      // blurRadius: 10,
                                      // offset: const Offset(5, 5),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  children: [
                                    heading1(context, "Engine Type",
                                        details['engine'] ?? 'N/A'),
                                    heading1(context, "Engine Capacity",
                                        details['enginecapacity'] ?? 'N/A'),
                                    heading1(context, "Transmission",
                                        details['transmission'] ?? 'N/A', 0),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ownerActions(BuildContext context, CardetailsViewModel viewModel) {
    final bool isSold = details['status']?.toString() == "sold";
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        button_helper(
          color: isSold ? Colors.grey : Colors.green,
          borderColor: isSold ? Colors.grey : Colors.green,
          onPress: isSold
              ? () {}
              : () async {
                  displayProgress(context);
                  final ok = await viewModel.markCarSold(details["_id"]);
                  if (!context.mounted) return;
                  hideProgress(context);
                  if (ok) {
                    details['status'] = "sold";
                    show_snackbar(context, "Marked as Sold");
                  }
                },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              text_helper(
                data: isSold ? "SOLD" : "Mark Sold",
                color: white,
                fontWeight: FontWeight.bold,
                size: 12,
              ),
              Icon(Icons.sell, color: white),
            ],
          ),
        ),
        button_helper(
          color: Colors.red,
          borderColor: Colors.red,
          onPress: () => _confirmDeleteCar(context, viewModel),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              text_helper(
                data: "Delete",
                color: white,
                fontWeight: FontWeight.bold,
                size: 12,
              ),
              Icon(Icons.delete, color: white),
            ],
          ),
        ),
      ],
    );
  }

  void _confirmDeleteCar(BuildContext context, CardetailsViewModel viewModel) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: appbarBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: customBlueColor, width: 1.2),
          ),
          title: text_helper(
            color: Colors.red,
            data: "DELETE",
            fontWeight: FontWeight.bold,
            size: 20,
          ),
          content: text_helper(data: "Delete this ad?", size: 14),
          actions: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                button_helper(
                  onPress: () => Navigator.pop(dialogContext),
                  child: text_helper(data: "No", size: 14),
                ),
                button_helper(
                  borderColor: Colors.red,
                  color: Colors.red,
                  onPress: () async {
                    displayProgress(dialogContext);
                    await viewModel.deleteCar(details["_id"]);
                    if (!dialogContext.mounted) return;
                    hideProgress(dialogContext);
                    Navigator.pop(dialogContext);
                    viewModel.toHomeView();
                  },
                  child: text_helper(data: "Yes", size: 14),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget heading1(BuildContext context, String data, String data2,
      [double height = 1]) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              text_helper(
                data: '$data:',
                fontWeight: FontWeight.bold,
                color: appbarBackgroundColor,
              ),
              horizontalSpaceSmall(context),
              Expanded(
                child: text_helper(
                  data: data2,
                  textAlign: TextAlign.start,
                ),
              ),
            ],
          ),
        ),
        Container(
          width: screenWidth(context),
          height: height,
          color: Colors.grey,
        ),
      ],
    );
  }

  Widget b(String data, IconData icons, BuildContext context) {
    return Column(
      children: [
        Icon(
          icons,
          color: appbarBackgroundColor,
        ),
        verticalSpaceTiny(context),
        text_helper(
          data: data,
        )
      ],
    );
  }

  @override
  CardetailsViewModel viewModelBuilder(
    BuildContext context,
  ) =>
      CardetailsViewModel();
}
