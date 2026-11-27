// import 'dart:math';

import 'package:flutter/material.dart';
import 'package:persistent_header_adaptive/persistent_header_adaptive.dart';
import 'package:nextfind/services/business_services.dart';
import 'package:nextfind/widgets/main_widgets.dart';
import 'package:nextfind/helpers/logger.dart';
import 'dart:math';
import 'package:nextfind/models/business_models.dart';

class BusinessPageGlobals {
  static ValueNotifier<int> currentIndex = ValueNotifier(0);
}

class BusinessLocationFullPage extends StatefulWidget {
  const BusinessLocationFullPage({super.key, required this.locationId});
  final String locationId;

  @override
  State<BusinessLocationFullPage> createState() =>
      BusinessLocationFullPageState();
}

class BusinessLocationFullPageState extends State<BusinessLocationFullPage> {
  late Future<BusinessLocation> _future;

  late ValueNotifier<int> currentIndex;

  static final ScrollController scrollController = ScrollController();
  static final ValueNotifier<double> scrollOffset = ValueNotifier(0.0);

  @override
  void initState() {
    super.initState();
    currentIndex = ValueNotifier(0);
    _future = BusinessService.getBusinessLocation(widget.locationId);
    scrollOffset.value = 0;
    scrollController.addListener(() {
      scrollOffset.value = scrollController.offset;
    });
  }

  @override
  Widget build(BuildContext context) {
    // super.build(context);
    return FutureBuilder(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot snapshot) {
          if (snapshot.hasData) {
            BusinessLocation businessLocation = snapshot.data!;

            String imageUrl = "No Url";

            if (businessLocation.imagePaths.isNotEmpty) {
              imageUrl = businessLocation.imagePaths[0];
            }
            return Scaffold(
                appBar: PreferredSize(
                  preferredSize: Size.fromHeight(60),
                  child: Container(
                      color: AppColors.barelyLeveled,
                      child: SafeArea(
                          child: ValueListenableBuilder(
                              valueListenable:
                                  BusinessLocationFullPageState.scrollOffset,
                              builder: (_, __, ___) {
                                final double rawProgress =
                                    (BusinessLocationFullPageState
                                                .scrollOffset.value /
                                            (390 + 50))
                                        .clamp(0, 1);
                                double scrollClamped =
                                    Curves.easeInExpo.transform(rawProgress);
                                // scrollClamped = 1;
                                return Row(
                                    mainAxisAlignment: MainAxisAlignment.start,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      IconButton(
                                          onPressed: () {
                                            Navigator.pop(context);
                                          },
                                          icon: Icon(
                                            Icons.arrow_back,
                                            size: 25,
                                          )),
                                      Opacity(
                                        opacity: scrollClamped,
                                        child: SizedBox(
                                            width: 200,
                                            child: MyText(
                                              size: 16,
                                              fontWeight: FontWeight.w600,
                                              businessLocation.name,
                                              maxlines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.left,
                                            )),
                                      ),
                                      Expanded(child: SizedBox()),
                                      IconButton(
                                          onPressed: () {},
                                          icon: Icon(
                                            Icons.favorite_border_rounded,
                                            size: 25,
                                          )),
                                      SizedBox(
                                        width: 10,
                                      )
                                    ]);
                              }))),
                ),
                body: BusinessLocationPageWidget(
                    businessLocation: businessLocation, imageUrl: imageUrl));
          } else if (snapshot.hasError) {
            log.e(
                "BusinessLocationFullPage || Error Getting Location Data || ${snapshot.error}");
            return ErrorWidget(snapshot.error!);
          } else {
            return const CircularProgressIndicator();
          }
        });
  }
}

class BusinessLocationPageWidget extends StatelessWidget {
  const BusinessLocationPageWidget(
      {super.key, required this.businessLocation, required this.imageUrl});

  final BusinessLocation businessLocation;
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    String ratingsText = "No Ratings";
    if (businessLocation.numRatings != null) {
      ratingsText =
          "${businessLocation.averageRating!.toStringAsFixed(2)}/10 (${businessLocation.numRatings!})";
    }

    String iconPath = businessIconLookupAlt[businessLocation.type]!;

    final Widget ratingWidget = businessLocation.numRatings != null
        ? Row(children: [
            MyText(
              (businessLocation.averageRating! / 2).toStringAsFixed(2),
              fontWeight: FontWeight.w600,
              color: AppColors.text,
              size: 17,
            ),
            const SizedBox(
              width: 5,
            ),
            Row(
              children: [
                ...List.generate(5, (starIndex) {
                  final scaledStarIndex = ((starIndex + 1) * 2).toDouble();

                  if (scaledStarIndex <=
                      businessLocation.averageRating! + 0.00001) {
                    return const Icon(
                      Icons.star_rounded,
                      color: AppColors.highlightText,
                      size: 30,
                    );
                  } else if (scaledStarIndex - businessLocation.averageRating! <
                      0.5) {
                    return const Icon(
                      Icons.star_half_rounded,
                      color: AppColors.highlightText,
                      size: 30,
                    );
                  } else {
                    return const Icon(
                      Icons.star_border_rounded,
                      color: AppColors.highlightText,
                      size: 30,
                    );
                  }
                })
              ],
            ),
            const SizedBox(
              width: 5,
            ),
            MyText(
              "(${businessLocation.numRatings!})",
              fontWeight: FontWeight.w600,
              color: AppColors.text,
              size: 17,
            ),
          ])
        : MyText(
            ratingsText,
            fontWeight: FontWeight.w600,
            color: AppColors.text,
            size: 17,
          );

    Widget unVerifiedBadge = const SizedBox();

    if (!businessLocation.verified) {
      unVerifiedBadge = Image.asset(
          "assets/icons/business_icons/unverified_badge.png",
          scale: 2.5);
    }

    return Scaffold(
        body: CustomScrollView(
      controller: BusinessLocationFullPageState.scrollController,
      slivers: [
        SliverToBoxAdapter(
            child: SizedBox(
                height: 390 + 50,
                child: Stack(
                  children: [
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: BaseImage(
                        borderRadius: BorderRadius.circular(0),
                        url: imageUrl,
                        height: 400,
                        width: MediaQuery.of(context).size.width,
                      ),
                    ),
                    Positioned(
                        top: 390,
                        left: 0,
                        right: 0,
                        child: Container(
                            height: 50,
                            decoration: const BoxDecoration(
                                color: AppColors.barelyLeveled,
                                borderRadius: BorderRadius.only(
                                    topLeft: Radius.circular(10),
                                    topRight: Radius.circular(10))),
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              child: Row(
                                children: [
                                  MyText(
                                    businessTypeLookup[businessLocation.type]!,
                                    color: AppColors.text,
                                    size: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  const SizedBox(width: 2),
                                  Image.asset(iconPath, width: 25, height: 25),
                                  const SizedBox(width: 10),
                                  ratingWidget,
                                ],
                              ),
                            ))),
                  ],
                ))),
        SliverPersistentHeader(
            pinned: true,
            delegate: _NotchDelegate(
                height: 45,
                child: OptionsNotch(
                    options: ["General", "Location", "Reviews", "Menu"]))),
        const SliverToBoxAdapter(
          child: SizedBox(
            height: 1000,
          ),
        )
      ],
    ));
  }
}

class _NotchDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;
  _NotchDelegate({required this.height, required this.child});
  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;
  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox.expand(child: child);
  }

  @override
  bool shouldRebuild(covariant _NotchDelegate oldDelegate) {
    return height != oldDelegate.height || child != oldDelegate.child;
  }
}

class OptionsNotch extends StatefulWidget {
  const OptionsNotch({super.key, required this.options, this.startIndex = 0});

  final List<String> options;
  final int startIndex;

  @override
  State<StatefulWidget> createState() => OptionsNotchState();
}

class OptionsNotchState extends State<OptionsNotch> {
  @override
  void initState() {
    super.initState();
    BusinessPageGlobals.currentIndex.value = widget.startIndex;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: MediaQuery.of(context).size.width + 10,
      // padding: const EdgeInsets.only(left: 10),
      height: 50,
      decoration: BoxDecoration(
        color: AppColors.barelyLeveled,
        borderRadius: const BorderRadius.only(
            bottomLeft: Radius.circular(0), bottomRight: Radius.circular(0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black
                .withValues(alpha: 0.15), // Shadow color and opacity
            spreadRadius: 4, // How much the shadow spreads
            blurRadius: 8, // Softness of the shadow
            offset: Offset(0, 10), // Changes position of shadow (x, y)
          ),
        ],
      ),
      child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 20,
            children: [
              // SizedBox(width: 5),
              ...List.generate(widget.options.length, (index) {
                return ValueListenableBuilder(
                    valueListenable: BusinessPageGlobals.currentIndex,
                    builder: (_, __, ___) {
                      final bool isSelected =
                          BusinessPageGlobals.currentIndex.value == index;
                      return AnimatedContainer(
                          duration: const Duration(
                              milliseconds: 2500), // <-- Animation speed
                          curve: Curves.easeInOut,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.leveled
                                : AppColors.barelyLeveled,
                            borderRadius: const BorderRadius.only(
                                bottomLeft: Radius.circular(0),
                                bottomRight: Radius.circular(0)),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: const BorderRadius.only(
                                bottomLeft: Radius.circular(00),
                                bottomRight: Radius.circular(00)),
                            child: InkWell(
                              borderRadius: const BorderRadius.only(
                                  bottomLeft: Radius.circular(00),
                                  bottomRight: Radius.circular(00)),
                              onTap: () {
                                BusinessPageGlobals.currentIndex.value = index;
                              },
                              splashColor:
                                  const Color.fromARGB(67, 93, 115, 63),
                              child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 20, vertical: 10),
                                  child: MyText(
                                    widget.options[index],
                                    color: isSelected
                                        ? AppColors.text
                                        : AppColors.deselected,
                                    size: 17,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                  )),
                            ),
                          ));
                    });
                //
              })
            ],
          )),
    );
  }
}

class GeneralPageWidget extends StatelessWidget {
  const GeneralPageWidget({super.key, required this.businessLocation});

  final BusinessLocation businessLocation;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 800,
    );
  }
}
