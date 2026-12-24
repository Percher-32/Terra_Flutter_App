// import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:persistent_header_adaptive/persistent_header_adaptive.dart';
import 'package:nextfind/services/business_services.dart';
import 'package:nextfind/services/search_services.dart';
import 'package:nextfind/services/tag_services.dart';
import 'package:nextfind/services/rating_services.dart';
import 'package:nextfind/widgets/main_widgets.dart';
import 'package:nextfind/widgets/rating_widgets.dart';
import 'package:nextfind/helpers/logger.dart';
import 'package:nextfind/helpers/location.dart';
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

  bool _isClosing = false;

  late ValueNotifier<int> currentIndex;

  late final DraggableScrollableController _sheetController;

  @override
  void initState() {
    super.initState();
    currentIndex = ValueNotifier(0);
    _future = BusinessService.getBusinessLocation(widget.locationId);

    _sheetController = DraggableScrollableController();

    _sheetController.addListener(_onSheetChanged);
  }

  @override
  void dispose() {
    _sheetController.removeListener(_onSheetChanged);
    _sheetController.dispose();
    super.dispose();
  }

  void _onSheetChanged() {
    if (_isClosing || !_sheetController.isAttached) return;

    if (_sheetController.size <= 0.2) {
      _isClosing = true;
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    // super.build(context);
    return DraggableScrollableSheet(
        controller: _sheetController,
        initialChildSize: 1,
        minChildSize: 0.1,
        maxChildSize: 1.0,
        snap: true,
        snapSizes: const [1.0],
        builder: (context, myScrollController) {
          return FutureBuilder(
              future: _future,
              builder: (BuildContext context, AsyncSnapshot snapshot) {
                if (snapshot.hasData) {
                  BusinessLocation businessLocation = snapshot.data!;

                  String imageUrl = "No Url";

                  if (businessLocation.imagePaths.isNotEmpty) {
                    imageUrl = businessLocation.imagePaths[0];
                  }
                  return Material(
                      color: Colors.transparent,
                      child: Scaffold(
                          appBar: PreferredSize(
                            preferredSize: const Size.fromHeight(60),
                            child: Container(
                                color: AppColors.background,
                                child: SafeArea(
                                    child: ListenableBuilder(
                                        listenable: myScrollController,
                                        builder: (context, child) {
                                          final scrollOffset =
                                              myScrollController.offset;
                                          final double rawProgress =
                                              (scrollOffset / (390 + 50))
                                                  .clamp(0, 1);
                                          double scrollClamped = Curves
                                              .easeInExpo
                                              .transform(rawProgress);
                                          // scrollClamped = 1;
                                          return Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.start,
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
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        businessLocation.name,
                                                        maxlines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        textAlign:
                                                            TextAlign.left,
                                                      )),
                                                ),
                                                Expanded(child: SizedBox()),
                                                IconButton(
                                                    onPressed: () {},
                                                    icon: Icon(
                                                      Icons
                                                          .favorite_border_rounded,
                                                      size: 25,
                                                    )),
                                                SizedBox(
                                                  width: 10,
                                                )
                                              ]);
                                        }))),
                          ),
                          body: BusinessLocationPageWidget(
                              businessLocation: businessLocation,
                              imageUrl: imageUrl,
                              controller: myScrollController)));
                } else if (snapshot.hasError) {
                  log.e(
                      "BusinessLocationFullPage || Error Getting Location Data || ${snapshot.error}");
                  return ErrorWidget(snapshot.error!);
                } else {
                  return const CircularProgressIndicator();
                }
              });
        });
  }
}

class BusinessLocationPageWidget extends StatefulWidget {
  const BusinessLocationPageWidget(
      {super.key,
      required this.businessLocation,
      required this.imageUrl,
      required this.controller});

  final BusinessLocation businessLocation;
  final ScrollController controller;
  final String imageUrl;

  @override
  State<BusinessLocationPageWidget> createState() =>
      _BusinessLocationPageWidgetState();
}

class _BusinessLocationPageWidgetState extends State<BusinessLocationPageWidget>
    with SingleTickerProviderStateMixin {
  late TabController tabController;
  late List options;
  late List<GlobalKey> sectionKeys;
  static bool isManualScrolling = false;
  late Map<GlobalKey, double> sectionHeightCache;
  // late _sheetController
  @override
  void initState() {
    super.initState();
    options = ["General", "Reviews", "Location", "Menu"];
    sectionHeightCache = {};
    sectionKeys = List.generate(options.length, (_) => GlobalKey());
    tabController =
        TabController(length: options.length, initialIndex: 0, vsync: this);

    widget.controller.addListener(onScroll);
  }

  void onScroll() {
    if (isManualScrolling) return;

    for (int i = 0; i < sectionKeys.length; i++) {
      final sectionKey = sectionKeys[i];
      final sectionContext = sectionKey.currentContext;
      if (sectionContext != null) {
        double? sectionHeight = null;
        if (!sectionHeightCache.containsKey(sectionKey)) {
          final sectionRenderBox =
              sectionContext.findRenderObject() as RenderBox?;
          if (sectionRenderBox != null && sectionRenderBox.hasSize) {
            final position = sectionRenderBox.localToGlobal(Offset.zero);
            sectionHeight = position.dy;
            sectionHeightCache[sectionKey] = position.dy;
          }
        } else {
          sectionHeight = sectionHeightCache[sectionKey];
        }

        if (sectionHeight == null) {
          return;
        }

        if (sectionHeight - widget.controller.offset >= 0 &&
            sectionHeight - widget.controller.offset < 250) {
          if (tabController.index != i) {
            tabController.animateTo(i);
          }
          break;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    String ratingsText = "No Ratings";
    if (widget.businessLocation.numRatings != null) {
      ratingsText =
          "${widget.businessLocation.averageRating!.toStringAsFixed(2)}/10 (${widget.businessLocation.numRatings!})";
    }

    String iconPath = businessIconLookupAlt[widget.businessLocation.type]!;

    final Widget ratingWidget = Row(children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        decoration: BoxDecoration(
            color: AppColors.primary, borderRadius: BorderRadius.circular(5)),
        child: Row(
          children: [
            const Icon(
              Icons.star_rounded,
              color: AppColors.text,
            ),
            const SizedBox(
              width: 5,
            ),
            LabelText(
              "${widget.businessLocation.averageRating?.toStringAsFixed(2) ?? "-"}",
              color: AppColors.text,
            ),
          ],
        ),
      ),
      SizedBox(width: 5),
      widget.businessLocation.averageRating == null
          ? SizedBox()
          : MyText(
              size: 17,
              fontWeight: FontWeight.w600,
              "(${widget.businessLocation.numRatings ?? "-"})",
              color: AppColors.paleText,
            )
    ]);

    Widget unVerifiedBadge = const SizedBox();

    if (!widget.businessLocation.verified) {
      unVerifiedBadge = Image.asset(
          "assets/icons/business_icons/unverified_badge.png",
          scale: 2.5);
    }

    return Scaffold(
        body: CustomScrollView(
      controller: widget.controller,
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
                        url: widget.imageUrl,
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
                                color: AppColors.background,
                                borderRadius: BorderRadius.only(
                                    topLeft: Radius.circular(10),
                                    topRight: Radius.circular(10))),
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              child: Row(
                                children: [
                                  MyText(
                                    businessTypeLookup[
                                        widget.businessLocation.type]!,
                                    color: AppColors.text,
                                    size: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  const SizedBox(width: 2),
                                  Image.asset(iconPath, width: 25, height: 25),
                                  const Expanded(child: SizedBox()),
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
                  keys: sectionKeys,
                  options: options,
                  tabController: tabController,
                ))),
        SliverToBoxAdapter(
          child: Container(
            key: sectionKeys[
                0], // <-- FIXED: Attached to a normal Container (RenderBox)
            child: GeneralPageWidget(businessLocation: widget.businessLocation),
          ),
        ),
        SliverToBoxAdapter(
          child: Container(
            key: sectionKeys[1],
            child: ReviewsPageWidget(businessLocation: widget.businessLocation),
          ),
        ),
        SliverToBoxAdapter(
          child: Container(
            key: sectionKeys[2],
            child:
                LocationPageWidget(businessLocation: widget.businessLocation),
          ),
        ),
        SliverToBoxAdapter(
          child: Container(
            key: sectionKeys[
                3], // <-- FIXED: Attached to a normal Container (RenderBox)
            child: ExtraPageWidget(businessLocation: widget.businessLocation),
          ),
        ),
      ],
    ));
    ;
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
  const OptionsNotch(
      {super.key,
      required this.tabController,
      required this.options,
      required this.keys});

  final TabController tabController;
  final List<GlobalKey> keys;
  final List options;

  @override
  State<StatefulWidget> createState() => OptionsNotchState();
}

class OptionsNotchState extends State<OptionsNotch> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
        color: AppColors.background,
        child: TabBar(
          controller: widget.tabController,
          isScrollable: true,
          onTap: (index) {
            _BusinessLocationPageWidgetState.isManualScrolling = true;
            widget.tabController.animateTo(index);

            final context = widget.keys[index].currentContext;
            if (context != null) {
              Scrollable.ensureVisible(
                context,
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeInOut,
              ).then((_) {
                _BusinessLocationPageWidgetState.isManualScrolling = false;
              });
            } else {
              _BusinessLocationPageWidgetState.isManualScrolling = false;
            }
          },
          indicator: const BoxDecoration(
            color: AppColors.leveled,
            borderRadius: BorderRadius.zero,
          ),
          indicatorWeight: 0.0,
          tabAlignment: TabAlignment.start,
          dividerColor: AppColors.leveled,
          dividerHeight: 2,
          padding: EdgeInsets.zero,
          labelColor: AppColors.text,
          unselectedLabelColor: AppColors.deselected,
          labelPadding: const EdgeInsets.symmetric(horizontal: 30.0),
          indicatorPadding: const EdgeInsets.symmetric(horizontal: -20.0),
          labelStyle:
              const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          unselectedLabelStyle:
              const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          tabs: widget.options.map((option) => Tab(text: option)).toList(),
        ));
  }
}

class GeneralPageWidget extends StatelessWidget {
  const GeneralPageWidget({super.key, required this.businessLocation});

  final BusinessLocation businessLocation;

  @override
  Widget build(BuildContext context) {
    final String place = businessLocation.address["road"] ??
        businessLocation.address["locality"] ??
        businessLocation.address["suburb"];

    final Widget ratingWidget = businessLocation.averageRating != null
        ? Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(5)),
              child: Row(
                children: [
                  const SizedBox(
                    width: 5,
                  ),
                  MyText(
                    size: 18,
                    fontWeight: FontWeight.w700,
                    businessLocation.averageRating!.toStringAsFixed(2),
                    color: AppColors.text,
                  ),
                  const Icon(
                    Icons.star_rounded,
                    color: AppColors.text,
                    size: 35,
                  ),
                ],
              ),
            ),
            SizedBox(width: 5),
            MyText(
              size: 18,
              fontWeight: FontWeight.w600,
              "(${businessLocation.numRatings} ratings)",
              color: AppColors.paleText,
            ),
          ])
        : const MyText(
            size: 18,
            fontWeight: FontWeight.w600,
            "no ratings yet",
            color: AppColors.paleText,
          );
    return Container(
      // height: 800,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      color: AppColors.background,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ratingWidget,
        const SizedBox(
          height: 10,
        ),
        Row(children: [
          Image.asset(
            businessIconLookup[businessLocation.type]!,
            width: 32,
            height: 32,
          ),
          SizedBox(width: 10),
          SubSubHeading("${businessTypeLookup[businessLocation.type]}"),
        ]),
        const SizedBox(
          height: 20,
        ),
        Wrap(children: [
          const Icon(
            Icons.location_on,
            size: 25,
          ),
          const SizedBox(
            width: 10,
          ),
          MyText(
            size: 16,
            fontWeight: FontWeight.w600,
            "${businessLocation.buildingNumber} $place",
            textAlign: TextAlign.left,
          ),
          Expanded(child: SizedBox()),
          ValueListenableBuilder(
              valueListenable: SearchServices.isMetric,
              builder: (_, isMetric, ___) {
                return Row(children: [
                  const Icon(
                    Icons.linear_scale_outlined,
                    size: 25,
                  ),
                  const SizedBox(
                    width: 10,
                  ),
                  MyText(
                    size: 16,
                    fontWeight: FontWeight.w600,
                    businessLocation.getFormattedDistanceFromUser(),
                    textAlign: TextAlign.left,
                  )
                ]);
              }),
        ]),
        const SizedBox(
          height: 10,
        ),
        const SizedBox(
          height: 10,
        ),
        businessLocation.description != null ||
                businessLocation.description != ""
            ? Column(children: [
                BodyText(
                  businessLocation.description!,
                  maxlines: 3,
                ),
                SizedBox(
                  height: 20,
                )
              ])
            : SizedBox(),
        const SubSubHeading("Tags"),
        Container(
            color: AppColors.background,
            padding: EdgeInsets.symmetric(vertical: 10),
            child: ConstrainedBox(
              constraints:
                  BoxConstraints(maxWidth: MediaQuery.of(context).size.width),
              child: ShaderMask(
                shaderCallback: (Rect bounds) {
                  return const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.transparent,
                      Colors.black,
                      Colors.black,
                      Colors.black,
                      Colors.black,
                      Colors.transparent
                    ],
                    stops: [0, 0.05, 0.20, 0.80, 0.95, 1.0],
                  ).createShader(bounds);
                },
                blendMode: BlendMode.dstIn,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 10,
                      ),
                      for (int tagId in businessLocation.tags) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 0),
                          decoration: BoxDecoration(
                            // color: AppColors.leveled,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Tooltip(
                              message:
                                  "Tap to Search for '${TagServices.tagLookup[tagId]!.name}'",
                              preferBelow: true,
                              verticalOffset: 24,
                              child: Material(
                                  color: AppColors.leveled,
                                  borderRadius: BorderRadius.circular(10),
                                  clipBehavior: Clip.hardEdge,
                                  child: InkWell(
                                    splashColor: AppColors.secondaryLeveled,
                                    highlightColor: AppColors.secondaryLeveled,
                                    onTap: () {
                                      SearchServices.searchBarController.text =
                                          TagServices.tagLookup[tagId]!.name;
                                      context
                                          .push('/search/initial/homepagetag');
                                    },
                                    child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 10),
                                        child: Row(children: [
                                          Image.asset(
                                            businessIconLookup[TagServices
                                                .tagLookup[tagId]!.category]!,
                                            width: 32,
                                            height: 32,
                                          ),
                                          SizedBox(width: 10),
                                          MyText(
                                            TagServices.tagLookup[tagId]!.name,
                                            size: 14,
                                            color: AppColors.text,
                                          )
                                        ])),
                                  ))),
                        ),
                        const SizedBox(width: 0),
                      ],
                    ],
                  ),
                ),
              ),
            )),
      ]),
    );
  }
}

class LocationPageWidget extends StatelessWidget {
  const LocationPageWidget({super.key, required this.businessLocation});

  final BusinessLocation businessLocation;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 500,
      color: AppColors.background,
      child: Column(
        children: [
          // Tooltip(
          //     message: "Tap to open up a ",
          //     preferBelow: true,
          //     verticalOffset: 24,
          //     child: Material(
          //         color: AppColors.leveled,
          //         borderRadius: BorderRadius.circular(10),
          //         clipBehavior: Clip.hardEdge,
          //         child: InkWell(
          //             splashColor: AppColors.secondaryLeveled,
          //             highlightColor: AppColors.secondaryLeveled,
          //             onTap: () async {
          //               await openDefaultMap(
          //                   businessLocation.location[0],
          //                   businessLocation.location[1],
          //                   businessLocation.name);
          //             },
          //             child: Padding(
          //               padding: const EdgeInsets.symmetric(
          //                   horizontal: 10, vertical: 10),
          //               child: MyText("Location"),
          //             ))))
        ],
      ),
    );
  }
}

class ReviewsPageWidget extends StatelessWidget {
  const ReviewsPageWidget({super.key, required this.businessLocation});

  final BusinessLocation businessLocation;

  @override
  Widget build(BuildContext context) {
    //! Replace this with an api call for the business's ratings
    return Container(
      height: 500,
      color: AppColors.background,
    );
    // return FutureBuilder(
    //     future: RatingServices.storeTestRatingData(),
    //     builder: (BuildContext context, AsyncSnapshot<void> snapshot) {
    //       log.i(RatingServices.cachedRatings);
    //       final List<int> myRatingsIds = RatingServices.cachedRatings.entries
    //           .where((entry) =>
    //               entry.value.locationId == businessLocation.locationId)
    //           .map((entry) => entry.key)
    //           .toList();

    //       return ListView.separated(
    //         separatorBuilder: (BuildContext context, int index) {
    //           return const SizedBox(height: 20);
    //         },
    //         itemBuilder: (BuildContext context, int index) {
    //           final ratingId = myRatingsIds[index];
    //           return ReviewBlock(ratingId: ratingId);
    //         },
    //         itemCount: myRatingsIds.length,
    //    `   );
    //     });
  }
}

class ExtraPageWidget extends StatelessWidget {
  const ExtraPageWidget({super.key, required this.businessLocation});

  final BusinessLocation businessLocation;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 800,
      color: AppColors.background,
      child: Column(),
    );
  }
}
