import 'dart:typed_data';

import 'package:nextfind/helpers/location.dart';
import 'package:nextfind/models/tag_models.dart';
import 'package:rapidfuzz/rapidfuzz.dart' as fuzz;
import 'package:flutter/material.dart';
import 'dart:math';

import 'package:nextfind/widgets/main_widgets.dart';
import 'package:nextfind/services/business_services.dart';
import 'package:nextfind/services/device_services.dart';
import 'package:nextfind/helpers/networking.dart';
import 'package:nextfind/services/user_services.dart';
import 'package:nextfind/services/tag_services.dart';
import 'package:nextfind/models/business_models.dart';
import 'package:nextfind/screens/searchpage.dart';
import 'package:nextfind/page_moves.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as map_gl;
import 'package:go_router/go_router.dart';

enum MainSearchPageMode { map, list, choosing, thumbnail }

enum BusinessMarkerLevel { full, reduced, mini }

class SearchPageGlobals {
  static double? cachedBusinessWidgetHeight;
  static Map<String, double> businessThumbnailOffsets = {};
  static final ValueNotifier<bool> runSearchTrigger = ValueNotifier(false);
  static final ValueNotifier<bool> reloadUserPositionTrigger =
      ValueNotifier(false);

  static final ValueNotifier<List<MiniBusinessLocation>> miniBusinessLocations =
      ValueNotifier([]);

  static bool hasWifi = false;

  static List<double> searchingLocation = [51.5074 + 0.006, -0.1278];
  static double searchRadius = 5;

  static map_gl.MapLibreMapController? mapController;


  
  static int? getBusinessLocationIndex(MiniBusinessLocation locationInput) {
    final index = SearchPageGlobals.miniBusinessLocations.value
        .indexWhere((miniBusinessLocation) {
      return miniBusinessLocation.locationId ==
          locationInput.locationId;
    });

    return index == -1 ? null : index;
  }


  static void setCachedBusinessHeight(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;

      final renderObject = context.findRenderObject();

      if (renderObject is RenderBox && renderObject.hasSize) {
        final height = renderObject.size.height;
        if (height > 40 &&
            SearchPageGlobals.cachedBusinessWidgetHeight != height) {
          SearchPageGlobals.cachedBusinessWidgetHeight = height;
          _reloadOffsets();
        }
      }
    });
  }

  static Future<void> reloadMap(
      {List<double>? location, double? radius}) async {
    if (SearchServices.searchBarController.text.isEmpty) {
      SearchServices.searchBarController.text = "All Businesses";
      SearchServices.businessSearches.add("All Businesses");
    }

    if (location == null) {
        await SearchServices.fixLocationInput();
      if (SearchServices.locationTextController.text == "Current Location" ||
          SearchServices.locationTextController.text.isEmpty) {
        if (UserService.userLocation.value != null) {
          final deviceLocation = await DeviceServices.getDeviceLocation();
          if (deviceLocation != null) {
            UserService.userLocation.value = deviceLocation;
            searchingLocation = deviceLocation;
            SearchServices.locationTextController.text = "Current Location";
          }
        }

        if (SearchServices.locationTextController.text.isEmpty) {
          SearchServices.locationTextController.text = "Current Map Location";
        }
      } else if (SearchServices.locationTextController.text ==
          "Current Map Location") {
      } else if (SearchServices.chosenSuggestion != null) {
        searchingLocation = SearchServices.chosenSuggestion!.latLng;
      }
    } else {
      searchingLocation = location;
      SearchServices.locationTextController.text = "Current Map Location";
    }

    if (radius != null) {
      searchRadius = radius;
    }

    runSearchTrigger.value = !runSearchTrigger.value;
  }

  static void reloadUserPosition() {
    reloadUserPositionTrigger.value = !reloadUserPositionTrigger.value;
  }

  static void changeMapLocation(List<double> newLocation,
      {Duration duration = const Duration(milliseconds: 300),
      double zoom = 16}) {
    if (mapController != null) {
      SearchPageGlobals.mapController!.animateCamera(
        duration: duration,
        map_gl.CameraUpdate.newLatLngZoom(
            map_gl.LatLng(newLocation[0], newLocation[1]), zoom),
      );
    }
  }

  static void _reloadOffsets() {
    double offset = 7;
    businessThumbnailOffsets = {};
    for (MiniBusinessLocation location
        in SearchPageGlobals.miniBusinessLocations.value) {
      businessThumbnailOffsets[location.locationId] = offset;
      offset += SearchPageGlobals.cachedBusinessWidgetHeight! + 40;
    }
  }

  static Future<void> runSearchApiCall() async {
    await Future.delayed(const Duration(seconds: 1));

    hasWifi = await Networking.isOnline();

    final random = Random();

    List<MiniBusinessLocation> values =
        (await BusinessService.getNearbyBusinesses(
      location: searchingLocation,
      maxdist: searchRadius,
      query: SearchServices.searchBarController.text,
      type: SearchServices.categoryIndex.value,
    ))!;

    values.shuffle();

    values = values.sublist(0, random.nextInt(values.length - 1) + 1);

    miniBusinessLocations.value = values;

    if (SearchPageGlobals.cachedBusinessWidgetHeight != null) {
      _reloadOffsets();
    }
  }
}

class SearchServices {
  static ValueNotifier<bool> isMetric = ValueNotifier(false);
  static Set<String> businessSearches = {};
  static List<LocationSuggestion> locationSearches = [];

  static int sortingByIndex = 1;
  static const List sortingByValues = ["Relevance", "Distance", "Rating"];

  static TextEditingController searchBarController =
      TextEditingController(text: "");

  static ValueNotifier<int?> categoryIndex = ValueNotifier(null);

  static const List<int> searchRadiusValues = [1, 3, 5, 10, 15, 20, 30, 50];
  static final ValueNotifier<int> searchRadiusIndex = () {
    final notifier = ValueNotifier(3);

    notifier.addListener(() {
      searchRadius = searchRadiusValues[notifier.value];
    });

    return notifier;
  }();
  static int searchRadius = searchRadiusValues[searchRadiusIndex.value];
  static LocationSuggestion? chosenSuggestion;

  static final TextEditingController locationTextController =
      TextEditingController();

  ///* To make sure that the location inputed is valid , and if it i
  static Future<void> fixLocationInput() async {
    if (SearchServices.chosenSuggestion == null) {
      if (SearchServices.locationTextController.text == "Current Location" ||
          SearchServices.locationTextController.text ==
              "Current Map Location") {
        return;
      }

      final functionResp = await getLocationSuggestions(
          SearchServices.locationTextController.text);
      if (functionResp.suggestions == null) {
        await _setLocationToPhysicalOrMapLocation();
      } else if (functionResp.suggestions!.isEmpty) {
        await _setLocationToPhysicalOrMapLocation();
      } else {
        final suggestion = functionResp.suggestions![0];
        SearchServices.setLocationToSuggestion(suggestion);
      }
    }
  }

  static Future<void> _setLocationToPhysicalOrMapLocation() async {
    if (UserService.userLocation.value == null) {
      await SearchServices.setLocationToMapLocation();
    } else {
      await SearchServices.setLocationToPhysicalLocation();
    }
  }

  static void setLocationToSuggestion(LocationSuggestion suggestion) {
    SearchServices.locationTextController.text =
        "${suggestion.name}, ${suggestion.subtitle}";
    chosenSuggestion = suggestion;
  }

  static Future<void> setLocationToPhysicalLocation() async {
    locationTextController.text = "Current Location";

    chosenSuggestion = null;
    // SearchPageGlobals.reloadUserPosition();
  }

  static Future<void> setLocationToMapLocation() async {
    locationTextController.text = "Current Map Location";

    chosenSuggestion = null;
    // SearchPageGlobals.reloadUserPosition();
  }

  static void addBusinessSearch(String query) {
    if (businessSearches.contains(query)) {
      businessSearches.add(query);
    }
  }

  static void addLocationSearch(LocationSuggestion suggestion) {
    if (locationSearches.contains(suggestion)) {
      locationSearches.add(suggestion);
    }
  }

  static List<dynamic> rankBusinessNamesAndTags(String query) {
    final lowerQuery = query.toLowerCase().trim();

    final scoredBusinesses = BusinessService.miniBusinessLocationLookup.values
        .map((miniBusinessLocation) {
      final name = miniBusinessLocation.name.toLowerCase();

      final r1 = fuzz.ratio(lowerQuery, name); // strict
      final r2 = fuzz.partialRatio(lowerQuery, name); // forgiving

      final score = ((r1 * 0.3) + (r2 * 0.7)).round();

      return {
        "type": "miniBusinessLocation",
        "item": miniBusinessLocation,
        "score": score
      };
    }).toList();

    final scoredTags = TagServices.tagLookup.values.map((tag) {
      final name = tag.name.toLowerCase();

      final r1 = fuzz.ratio(lowerQuery, name); // strict
      final r2 = fuzz.partialRatio(lowerQuery, name); // forgiving

      final score = ((r1 * 0.3) + (r2 * 0.7)).round();

      return {"type": "tag", "item": tag, "score": score};
    }).toList();

    final allRanked = [...scoredBusinesses, ...scoredTags];

    allRanked.sort((a, b) {
      final sb = b["score"] as int;
      final sa = a["score"] as int;
      return sb.compareTo(sa);
    });

    return allRanked
        .where((e) => (e["score"] as int) >= 40) // ← threshold here
        .map((e) {
      if (e["type"] == "miniBusinessLocation") {
        return e["item"] as MiniBusinessLocation;
      } else {
        return e["item"] as Tag;
      }
    }).toList();
  }

  static Future<int> getIndexableSearchData() async {
    //! Replace this with a cutom made API call to get the most relevant businesses
    await BusinessService.getNearbyBusinesses(
      location: SearchPageGlobals.searchingLocation,
      query: SearchServices.searchBarController.text,
      maxdist: 200,
      type: SearchServices.categoryIndex.value,
    );

    await TagServices.getAllTags();
    return 1;
  }

  static void filterDropDown(BuildContext parentContext) {
    Map<dynamic, Widget> allIcons = {};
    Map<dynamic, Widget> allIconsAlt = {};

    for (int? index in businessIconLookup.keys) {
      Widget widget = const SizedBox();
      Widget widgetAlt = const SizedBox();
      if (index != null) {
        widget = Image.asset(
          businessIconLookup[index]!,
          width: 32,
          height: 32,
        );

        widgetAlt = Image.asset(
          businessIconLookupAlt[index]!,
          width: 32,
          height: 32,
        );
      }

      allIcons[index] = widget;
      allIconsAlt[index] = widgetAlt;
    }

    showModalBottomSheet(
      context: parentContext,
      backgroundColor: AppColors.leveled,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (builderContext) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            spacing: 0,
            mainAxisSize: MainAxisSize.min,
            children: [
              const SubHeading(
                "Search Settings",
                color: AppColors.text,
                // size: 30,
              ),
              const SizedBox(height: 10),
              const SizedBox(height: 20),
              const LabelText(
                "Sort By",
                color: AppColors.text,
              ),
              const SizedBox(height: 10),
              MyMultiToggle(
                initial: SearchServices.sortingByIndex,
                options: SearchServices.sortingByValues,
                onChanged: (val) {
                  SearchServices.sortingByIndex = val;
                },
              ),
              const SizedBox(height: 20),
              ValueListenableBuilder(
                valueListenable: SearchServices.searchRadiusIndex,
                builder: (_, __, ___) {
                  return MyMainSlider(
                    distances: SearchServices.searchRadiusValues,
                    onChanged: (distanceIndex) {
                      SearchServices.searchRadiusIndex.value = distanceIndex;
                    },
                    startValue: SearchServices.searchRadiusIndex.value,
                  );
                },
              ),
              const SizedBox(height: 10),
              MyMultiToggle(
                initial: SearchServices.isMetric.value ? 0 : 1,
                options: const [
                  "Kilometers",
                  "Miles",
                ],
                onChanged: (val) {
                  SearchServices.isMetric.value =
                      !SearchServices.isMetric.value;
                },
              ),
              const SizedBox(height: 20),
              const LabelText(
                "Category",
                color: AppColors.text,
              ),
              const SizedBox(height: 10),
              const CategoryDropDown(),
              const SizedBox(height: 20),
              const LabelText(
                "Tags",
                color: AppColors.text,
              ),
              const SizedBox(height: 10),
              TagServices.showChosenTagWidget(parentContext),
              const SizedBox(height: 40),
              MyButton(
                height: 60,
                width: 300,
                child: const MyText("Search", color: AppColors.text),
                onPressed: () {
                  goToSearchPage(parentContext);
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class MySearchBar extends StatefulWidget {
  const MySearchBar({super.key, required this.tag});

  final String tag;

  @override
  State<MySearchBar> createState() => _MySearchBarState();
}

class _MySearchBarState extends State<MySearchBar> with RouteAware {
  final FocusNode myFocus = FocusNode();
  late ValueNotifier<bool> updateSearchBarTrigger;

  @override
  void initState() {
    super.initState();
    updateSearchBarTrigger = ValueNotifier(false);
    SearchServices.searchBarController.addListener(_updateSearchBar);
    SearchServices.locationTextController.addListener(_updateSearchBar);
  }

  void _updateSearchBar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    myFocus.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
        onTap: () {
          context.push('/search/initial/${widget.tag}');
        },
        child: Hero(
            tag: widget.tag, // Must match the tag on the full screen
            child: ValueListenableBuilder(
                valueListenable: updateSearchBarTrigger,
                builder: (_, __, ___) {
                  final Widget widgetOnViewBar = SearchServices
                              .searchBarController.text.isEmpty &&
                          SearchServices.locationTextController.text.isEmpty
                      ? const Row(children: [
                          Icon(
                            Icons.search,
                            size: 25,
                          ),
                          SizedBox(width: 5),
                          Flexible(
                              child: MyText(
                            "type of business, business name , business specialty",
                            size: 15,
                            color: AppColors.deselected,
                            overflow: TextOverflow.ellipsis,
                            maxlines: 1,
                            textAlign: TextAlign.left,
                          )),
                          SizedBox(width: 10),
                        ])
                      : Row(children: [
                          const Icon(
                            Icons.search,
                            size: 20,
                          ),
                          const SizedBox(width: 5),
                          SearchServices.searchBarController.text == ""
                              ? SizedBox()
                              : Flexible(
                                  child: GestureDetector(
                                      onTap: () {
                                        context.push(Uri(
                                            path:
                                                '/search/initial/${widget.tag}',
                                            queryParameters: {
                                              'startOn': "query"
                                            }).toString());
                                      },
                                      child: MyText(
                                        SearchServices.searchBarController.text,
                                        size: 15,
                                        color: AppColors.text,
                                        overflow: TextOverflow.ellipsis,
                                        maxlines: 1,
                                        textAlign: TextAlign.left,
                                      ))),
                          // Flexible(child: SizedBox(width: 100)),
                          SearchServices.searchBarController.text == ""
                              ? SizedBox()
                              : const SizedBox(width: 20),

                          Expanded(
                              // flex: 2,
                              child: GestureDetector(
                            onTap: () {
                              context.push(Uri(
                                      path: '/search/initial/${widget.tag}',
                                      queryParameters: {'startOn': "location"})
                                  .toString());
                            },
                            child: MyText(
                              SearchServices.locationTextController.text,
                              size: 15,
                              color: AppColors.deselected,
                              overflow: TextOverflow.ellipsis,
                              maxlines: 1,
                              textAlign: TextAlign.left,
                            ),
                          )),
                          const SizedBox(width: 10),
                        ]);

                  return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Container(
                        padding: const EdgeInsets.only(
                            left: 10, right: 30, top: 10, bottom: 10),
                        // height: 50,
                        decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: AppColors.secondaryLeveled, width: 2)),
                        child: widgetOnViewBar,
                      ));
                })));
  }
}
