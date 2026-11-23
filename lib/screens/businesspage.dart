// import 'dart:math';

import 'package:flutter/material.dart';
import 'package:persistent_header_adaptive/persistent_header_adaptive.dart';
import 'package:nextfind/services/business_services.dart';
import 'package:nextfind/widgets/main_widgets.dart';
import 'package:nextfind/helpers/logger.dart';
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

  @override
  void initState() {
    super.initState();
    currentIndex = ValueNotifier(0);
    _future = BusinessService.getBusinessLocation(widget.locationId);
  }

  @override
  Widget build(BuildContext context) {
    // super.build(context);
    return Scaffold(
        body: FutureBuilder(
            future: _future,
            builder: (BuildContext context, AsyncSnapshot snapshot) {
              if (snapshot.hasData) {
                BusinessLocation businessLocation = snapshot.data!;

                String imageUrl = "No Url";

                if (businessLocation.imagePaths.isNotEmpty) {
                  imageUrl = businessLocation.imagePaths[0];
                }

                return BusinessLocationPageWidget(
                    businessLocation: businessLocation, imageUrl: imageUrl);
              } else if (snapshot.hasError) {
                log.e(
                    "BusinessLocationFullPage || Error Getting Location Data || ${snapshot.error}");
                return ErrorWidget(snapshot.error!);
              } else {
                return const CircularProgressIndicator();
              }
            }));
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

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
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
                left: -10,
                child: Container(
                    height: 50,
                    width: MediaQuery.of(context).size.width + 20,
                    decoration: BoxDecoration(
                        color: AppColors.leveled,
                        borderRadius: BorderRadius.circular(100)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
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
        )),
        // SliverAppBar(
        //   expandedHeight: 445,
        //   pinned: true,
        //   backgroundColor: AppColors.leveled,
        //   elevation: 0,
        //   scrolledUnderElevation: 0.0,
        //   title: SubSubHeading(
        //     businessLocation.name,
        //   ),
        //   leading: IconButton(
        //     icon: const Icon(Icons.arrow_back,
        //         color: AppColors.text), // Set your custom color here
        //     onPressed: () => Navigator.maybePop(context),
        //   ),
        //   actions: [
        //     unVerifiedBadge,
        //     const SizedBox(width: 16),
        //   ],

        //   flexibleSpace: FlexibleSpaceBar(
        //     background: Stack(
        //       children: [
        //         Positioned(
        //           top: 0,
        //           left: 0,
        //           right: 0,
        //           child: BaseImage(
        //             borderRadius: BorderRadius.circular(0),
        //             url: imageUrl,
        //             height: 400,
        //             width: MediaQuery.of(context).size.width,
        //           ),
        //         ),
        //         Positioned(
        //             top: 390,
        //             left: -10,
        //             child: Container(
        //                 height: 50,
        //                 width: MediaQuery.of(context).size.width + 20,
        //                 decoration: BoxDecoration(
        //                     color: AppColors.leveled,
        //                     borderRadius: BorderRadius.circular(100)),
        //                 child: Padding(
        //                   padding: const EdgeInsets.symmetric(horizontal: 20),
        //                   child: Row(
        //                     children: [
        //                       MyText(
        //                         businessTypeLookup[businessLocation.type]!,
        //                         color: AppColors.text,
        //                         size: 17,
        //                         fontWeight: FontWeight.w700,
        //                       ),
        //                       const SizedBox(width: 2),
        //                       Image.asset(iconPath, width: 25, height: 25),
        //                       const SizedBox(width: 10),
        //                       ratingWidget,
        //                     ],
        //                   ),
        //                 ))),
        //       ],
        //     ),
        //   ),

        // 3. The OptionsNotch stays pinned right below the app bar title when scrolling
        // bottom: PreferredSize(
        // preferredSize: const Size.fromHeight(60.0),
        // child:
        AdaptiveHeightSliverPersistentHeader(
          pinned: true,
          child: Container(
            padding: const EdgeInsets.all(16),
            color: Colors.blue,
            child: const Column(
              mainAxisSize:
                  MainAxisSize.min, // Fits whatever content you put here!
              children: [
                Text('Auto-sizing Header',
                    style: TextStyle(color: Colors.white, fontSize: 20)),
                SizedBox(height: 20),
                TextField(decoration: InputDecoration(hintText: 'Search...')),
              ],
            ),
          ),
        ),
        // SliverPersistentHeader(
        //   pinned: true,
        //   delegate: CustomHeaderDelegate(
        //       businessLocation: businessLocation, imageUrl: imageUrl),
        // ),
        // const OptionsNotch(
        //   options: [
        //     "General",
        //     "Photos",
        //     "Reviews",
        //     "Location",
        //   ],
        // ),
        // ),
        // ),

        // 4. Your Tab Content below
        SliverToBoxAdapter(
          child: ValueListenableBuilder(
            valueListenable: BusinessPageGlobals.currentIndex,
            builder: (_, currentIndex, __) {
              if (currentIndex == 0) {
                return GeneralPageWidget(businessLocation: businessLocation);
              }
              return const SizedBox();
            },
          ),
        ),
      ],
    );
  }
}

class CustomHeaderDelegate extends SliverPersistentHeaderDelegate {
  CustomHeaderDelegate(
      {required this.businessLocation, required this.imageUrl});
  final BusinessLocation businessLocation;
  final String imageUrl;

  @override
  double get maxExtent => 1000.0; // Height when fully expanded

  @override
  double get minExtent => 80.0; // Height of the pinned notch/toolbar

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    // shrinkOffset goes from 0.0 to (maxExtent - minExtent)
    // You can use this to calculate custom animations, opacity, or widget swaps!
    final progress = shrinkOffset / (maxExtent - minExtent);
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

    return Container(
      color: AppColors.background,
      child: Center(
        child: progress < 0.5
            ? Stack(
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
                      left: -10,
                      child: Container(
                          height: 50,
                          width: MediaQuery.of(context).size.width + 20,
                          decoration: BoxDecoration(
                              color: AppColors.leveled,
                              borderRadius: BorderRadius.circular(100)),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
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
              )
            : OptionsNotch(
                options: [
                  "General",
                  "Photos",
                  "Reviews",
                  "Location",
                ],
              ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) =>
      true;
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
      // height: 60,
      decoration: BoxDecoration(
        color: AppColors.leveled,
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

                      return Material(
                        color: isSelected
                            ? AppColors.secondaryLeveled
                            : AppColors.leveled,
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
                          splashColor: const Color.fromARGB(67, 93, 115, 63),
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
                      );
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
