import 'package:nextfind/models/tag_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextfind/services/device_services.dart';
import 'package:nextfind/services/user_services.dart';
import 'package:nextfind/widgets/main_widgets.dart';
import 'package:nextfind/services/business_services.dart';
import 'package:nextfind/services/search_services.dart';
import 'package:nextfind/services/tag_services.dart';
import 'package:nextfind/helpers/location.dart';
import 'package:nextfind/page_moves.dart';
import 'package:http/http.dart' as http;
import 'package:go_router/go_router.dart';

class FullScreenSearchWidget extends StatefulWidget {
  const FullScreenSearchWidget({super.key, required this.tag, this.startOn});

  final String tag;
  final String? startOn;

  @override
  State<StatefulWidget> createState() => _FullScreenSearchWidgetState();
}

class _FullScreenSearchWidgetState extends State<FullScreenSearchWidget> {
  late FocusNode searchBarFocusNode;
  late FocusNode locationInputFocusNode;
  late ValueNotifier<bool> recheckFocusValueListenableTrigger;

  @override
  void initState() {
    super.initState();
    searchBarFocusNode = FocusNode();
    locationInputFocusNode = FocusNode();
    recheckFocusValueListenableTrigger = ValueNotifier(true);

    // if (SearchServices.chosenSuggestion == null) {
    //   _setLocationToMyLocation();
    // }

    searchBarFocusNode.addListener(() async {
      recheckFocusTrigger();
    });
    locationInputFocusNode.addListener(() async {
      recheckFocusTrigger();

      await fixLocationInput();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (widget.startOn == "location") {
        locationInputFocusNode.requestFocus();
      } else if (widget.startOn == "query") {
        searchBarFocusNode.requestFocus();
      }

      if (UserService.userLocation.value == null) {
        await DeviceServices.getDeviceLocation();
        setState(() {});
      }

      if (UserService.userLocation.value != null) {
        await SearchServices.setLocationToPhysicalLocation();
      }
    });
  }

  ///* To make sure that the location inputed is valid , and if it i
  Future<void> fixLocationInput() async {
    if (!locationInputFocusNode.hasFocus &&
        SearchServices.chosenSuggestion == null) {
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
      searchBarFocusNode.requestFocus();
    }
  }

  Future<void> _setLocationToPhysicalOrMapLocation() async {
    if (UserService.userLocation.value == null) {
      await SearchServices.setLocationToMapLocation();
    } else {
      await SearchServices.setLocationToPhysicalLocation();
    }
  }

  void recheckFocusTrigger() {
    recheckFocusValueListenableTrigger.value =
        !recheckFocusValueListenableTrigger.value;
  }

  @override
  void dispose() {
    super.dispose();
    searchBarFocusNode.dispose();
    locationInputFocusNode.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
        child: Scaffold(
            backgroundColor: AppColors.background,
            body: SafeArea(
                child: Hero(
                    tag: widget.tag,
                    child: Material(
                        color: Colors.transparent,
                        child: Stack(alignment: Alignment.center, children: [
                          Column(children: [
                            const SizedBox(
                              height: 30,
                            ),
                            SizedBox(
                              width: MediaQuery.of(context).size.width,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: MyTextInputWidget(
                                      selectAll: true,
                                      leadingDistance: 0,
                                      hint:
                                          "type of business, business name or business specialty",
                                      padding: const EdgeInsets.only(
                                          left: 10, right: 10),
                                      startIcon: IconButton(
                                        onPressed: () {
                                          context.pop();
                                        },
                                        highlightColor: AppColors.leveled,
                                        splashColor: AppColors.leveled,
                                        icon: Icon(
                                          color: AppColors.text,
                                          Icons.arrow_back,
                                          size: 25,
                                        ),
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                            color: AppColors.leveled, width: 3),
                                      ),
                                      height: 50,
                                      fontWeight: FontWeight.w600,
                                      focusNode: searchBarFocusNode,
                                      hintFontWeight: FontWeight.w600,
                                      controller:
                                          SearchServices.searchBarController,
                                      onSubmitted: (_) {
                                        goToSearchPage(context);
                                      },
                                      size: 16,
                                    ),
                                  ),
                                  IconButton(
                                      padding: EdgeInsets.all(10),
                                      style: IconButton.styleFrom(
                                          backgroundColor: AppColors.leveled,
                                          foregroundColor: AppColors
                                              .paleText, // Sets the color of the icon itself
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10))),
                                      onPressed: () {
                                        SearchServices.filterDropDown(context);
                                      },
                                      icon: Icon(
                                        Icons.tune,
                                        size: 30,
                                      )),
                                  SizedBox(width: 10)
                                ],
                              ),
                            ),
                            const SizedBox(
                              height: 10,
                            ),
                            MyTextInputWidget(
                                selectAll: true,
                                hint:
                                    "enter a name of street, Postcode , geographical area",
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                internalPadding: EdgeInsets.only(left: 10),
                                decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                        color: AppColors.leveled, width: 3)),
                                height: 50,
                                focusNode: locationInputFocusNode,
                                fontWeight: FontWeight.w600,
                                hintFontWeight: FontWeight.w600,
                                startIcon: const Icon(
                                  color: AppColors.text,
                                  Icons.location_on_sharp,
                                  size: 25,
                                ),
                                controller:
                                    SearchServices.locationTextController,
                                onTap: () {},
                                onSubmitted: (_) {
                                  searchBarFocusNode.requestFocus();
                                },
                                size: 16),
                            ValueListenableBuilder(
                                valueListenable:
                                    recheckFocusValueListenableTrigger,
                                builder: (_, __, ___) {
                                  if (locationInputFocusNode.hasFocus) {
                                    return ValueListenableBuilder(
                                        valueListenable: SearchServices
                                            .locationTextController,
                                        builder: (_, __, ___) {
                                          SearchServices.chosenSuggestion =
                                              null;
                                          return FutureBuilder(
                                              future: getLocationSuggestions(
                                                  SearchServices
                                                      .locationTextController
                                                      .text),
                                              builder: (context, snapshot) {
                                                if (snapshot.hasError) {
                                                  return const ErrorOccuredWidget();
                                                } else if (snapshot
                                                        .connectionState ==
                                                    ConnectionState.waiting) {
                                                  return const Center(
                                                      child:
                                                          CircularProgressIndicator(
                                                    color: AppColors.text,
                                                  ));
                                                } else {
                                                  return LocationSearchResults(
                                                      snapshot,
                                                      searchBarFocusNode:
                                                          searchBarFocusNode);
                                                }
                                              });
                                        });
                                  } else {
                                    return FutureBuilder(
                                        future: SearchServices
                                            .getIndexableSearchData(),
                                        builder: (context, snapshot) {
                                          if (snapshot.hasData) {
                                            return ValueListenableBuilder(
                                                valueListenable: SearchServices
                                                    .searchBarController,
                                                builder: (_, __, ___) {
                                                  final bool isQueryEmpty =
                                                      SearchServices
                                                          .searchBarController
                                                          .text
                                                          .isEmpty;

                                                  List<dynamic> recentSearches =
                                                      isQueryEmpty
                                                          ? SearchServices
                                                              .businessSearches
                                                              .toList()
                                                              .sublist(
                                                                  0,
                                                                  SearchServices
                                                                      .businessSearches
                                                                      .length
                                                                      .clamp(
                                                                          0, 5))
                                                          : [];

                                                  final List rankedItems =
                                                      isQueryEmpty
                                                          ? [
                                                              ...recentSearches,
                                                              ...TagServices.searchSimilarTags(
                                                                  "restraunt",
                                                                  TagServices
                                                                      .tagLookup
                                                                      .values
                                                                      .toList())
                                                            ]
                                                          : SearchServices
                                                              .rankBusinessNamesAndTags(
                                                                  SearchServices
                                                                      .searchBarController
                                                                      .text);

                                                  return Expanded(
                                                      child: ListView.separated(
                                                    separatorBuilder:
                                                        (_, index) {
                                                      return index == 0 ||
                                                              index ==
                                                                  recentSearches
                                                                      .length
                                                          ? SizedBox()
                                                          : const Divider(
                                                              color: AppColors
                                                                  .leveled,
                                                              height: 2,
                                                              thickness: 1,
                                                            );
                                                    },
                                                    itemBuilder:
                                                        (BuildContext context,
                                                            int index) {
                                                      index = index - 1;
                                                      if (index == -1) {
                                                        return SizedBox(
                                                            height: 30);
                                                      }
                                                      if (index <
                                                          recentSearches
                                                              .length) {
                                                        return Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            index == 0
                                                                ? const Row(
                                                                    children: [
                                                                        SizedBox(
                                                                            width:
                                                                                20),
                                                                        MyText(
                                                                          "Recent Searches",
                                                                          textAlign:
                                                                              TextAlign.left,
                                                                          size:
                                                                              20,
                                                                          fontWeight:
                                                                              FontWeight.w700,
                                                                        )
                                                                      ])
                                                                : const SizedBox(),
                                                            ListTile(
                                                              title: MyText(
                                                                rankedItems[
                                                                    index],
                                                                size: 15,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                              textColor:
                                                                  AppColors
                                                                      .text,
                                                              leading: const Icon(
                                                                  Icons
                                                                      .history_outlined,
                                                                  color:
                                                                      AppColors
                                                                          .text,
                                                                  size: 30),
                                                              onTap: () {
                                                                SearchServices
                                                                        .searchBarController
                                                                        .text =
                                                                    rankedItems[
                                                                        index];

                                                                goToSearchPage(
                                                                    context);
                                                              },
                                                            ),
                                                            index ==
                                                                    recentSearches
                                                                            .length -
                                                                        1
                                                                ? const Column(
                                                                    children: [
                                                                        Divider(
                                                                          color:
                                                                              AppColors.leveled,
                                                                          height:
                                                                              2,
                                                                          thickness:
                                                                              1,
                                                                        ),
                                                                        SizedBox(
                                                                            height:
                                                                                10),
                                                                        Row(
                                                                            children: [
                                                                              SizedBox(width: 20),
                                                                              MyText(
                                                                                "Suggestions",
                                                                                textAlign: TextAlign.left,
                                                                                size: 20,
                                                                                fontWeight: FontWeight.w700,
                                                                              )
                                                                            ]),
                                                                        SizedBox(
                                                                            height:
                                                                                10)
                                                                      ])
                                                                : const SizedBox(),
                                                          ],
                                                        );
                                                      } else {
                                                        final searchItem =
                                                            rankedItems[index];
                                                        return searchItem
                                                                    .runtimeType ==
                                                                Tag
                                                            ? ListTile(
                                                                title: MyText(
                                                                  searchItem
                                                                      .name,
                                                                  size: 15,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                ),
                                                                textColor:
                                                                    AppColors
                                                                        .text,
                                                                leading:
                                                                    Image.asset(
                                                                  businessIconLookup[
                                                                      searchItem
                                                                          .category]!,
                                                                  width: 45,
                                                                  height: 45,
                                                                ),
                                                                onTap: () {
                                                                  SearchServices
                                                                          .searchBarController
                                                                          .text =
                                                                      searchItem
                                                                          .name;
                                                                  SearchServices
                                                                      .businessSearches
                                                                      .add(SearchServices
                                                                          .searchBarController
                                                                          .text);

                                                                  goToSearchPage(
                                                                      context);
                                                                })
                                                            : ListTile(
                                                                title: MyText(
                                                                  "${searchItem.name} ${searchItem.address["road"] ?? searchItem.address["locality"] ?? searchItem.address["postcode"]}",
                                                                  size: 15,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                ),
                                                                textColor:
                                                                    AppColors
                                                                        .text,
                                                                leading: BaseImage(
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                            10),
                                                                    width: 45,
                                                                    height: 45,
                                                                    url: searchItem
                                                                            .thumbnailPath ??
                                                                        "No Url"),
                                                                onTap: () {
                                                                  context.push(
                                                                      "/business-location/${searchItem.locationId}");
                                                                  SearchServices
                                                                      .businessSearches
                                                                      .add(SearchServices
                                                                          .searchBarController
                                                                          .text);
                                                                });
                                                      }
                                                    },
                                                    // shrinkWrap: true,
                                                    scrollDirection:
                                                        Axis.vertical,
                                                    itemCount:
                                                        rankedItems.length + 1,
                                                  ));
                                                });
                                          } else if (snapshot.hasError) {
                                            showErrorMessage(context,
                                                snapshot.error.toString());
                                            return const SizedBox();
                                          } else {
                                            return CircularProgressIndicator(
                                              color: AppColors.text,
                                            );
                                          }
                                        });
                                  }
                                }),
                          ]),
                          Positioned(
                              bottom: 10,
                              left: MediaQuery.of(context).size.width / 8,
                              child: Material(
                                  color: AppColors.secondaryLeveled,
                                  borderRadius: BorderRadius.circular(10),
                                  clipBehavior: Clip.hardEdge,
                                  child: InkWell(
                                    splashColor: AppColors.primary,
                                    highlightColor: AppColors.primary,
                                    onTap: () {
                                      goToSearchPage(context);
                                    },
                                    child: const SizedBox(
                                        width: 300,
                                        height: 50,
                                        child: Center(
                                            child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                              MyText(
                                                "Go To Map",
                                                size: 20,
                                                color: AppColors.paleText,
                                              ),
                                              SizedBox(width: 10),
                                              Icon(
                                                Icons.map_rounded,
                                                size: 30,
                                                color: AppColors.paleText,
                                              )
                                            ]))),
                                  )))
                        ]))))));
  }
}

//* Helper Widgets

class ErrorOccuredWidget extends StatelessWidget {
  const ErrorOccuredWidget({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return const Padding(
        padding: EdgeInsets.symmetric(vertical: 50, horizontal: 50),
        child: Column(spacing: 20, children: [
          MyText(
            "Error Occured",
            textAlign: TextAlign.center,
            color: AppColors.redHighlight,
            size: 25,
            fontWeight: FontWeight.w900,
          ),
          MyText(
            "Sorry , an error has occured when searching location results",
            textAlign: TextAlign.center,
            size: 15,
            fontWeight: FontWeight.w700,
          )
        ]));
  }
}

class LocationSearchResults extends StatelessWidget {
  const LocationSearchResults(this.snapshot,
      {super.key, required this.searchBarFocusNode});

  final AsyncSnapshot<
          ({List<LocationSuggestion>? suggestions, http.Response response})>
      snapshot;
  final FocusNode searchBarFocusNode;

  @override
  Widget build(BuildContext context) {
    final suggestionResponse = snapshot.data!;
    Widget informationWidget = const SizedBox();

    if (suggestionResponse.suggestions == null) {
      if (suggestionResponse.response.body == "No query inputed") {
        informationWidget = const SearchForLocationWidget();
      } else {
        informationWidget = const ErrorOccuredWidget();
      }
    } else if (suggestionResponse.suggestions!.isEmpty) {
      informationWidget =
          NoLocationResultsWidget(SearchServices.locationTextController.text);
    }

    final List<LocationSuggestion> suggestions =
        suggestionResponse.suggestions ?? [];

    // if (SearchServices.locationTextController.text == "Current Location") {
    //   return SizedBox();
    // }

    return Expanded(
        child: ListView.separated(
      separatorBuilder: (_, __) {
        return const Divider(
          color: AppColors.leveled,
          height: 2,
          thickness: 1,
        );
      },
      itemBuilder: (BuildContext context, int index) {
        if (index == suggestions.length + 3) {
          return const Column(children: [
            SizedBox(height: 20),
            Padding(
                padding: EdgeInsetsGeometry.symmetric(horizontal: 40),
                child: MyText(
                    "Results Powered by Geoapify \n © OpenStreetMap contributors",
                    size: 12,
                    textAlign: TextAlign.center,
                    color: AppColors.secondaryText))
          ]);
        } else if (index == 0) {
          if (UserService.userLocation.value != null) {
            return UserLocationListTileWidget(searchBarFocusNode);
          } else {
            return SizedBox();
          }
        } else if (index == 1) {
          if (UserService.userLocation.value != null) {
            return MapLocationListTileWidget(searchBarFocusNode);
          } else {
            return SizedBox();
          }
        } else if (index == 2) {
          return informationWidget;
        }

        final suggestion = suggestions[index - 3];

        final Map<String, IconData> iconLookup = {
          "city": Icons.location_city_rounded,
          "county": Icons.location_city_rounded
        };

        return Tooltip(
            message: "tap to search for businesses near '${suggestion.name}' ",
            child: ListTile(
                title: MyText(
                  suggestion.name,
                  size: 15,
                  fontWeight: FontWeight.w600,
                ),
                subtitle: MyText(
                  suggestion.subtitle,
                  size: 12,
                  fontWeight: FontWeight.w600,
                ),
                textColor: AppColors.text,
                leading: Icon(
                  iconLookup[suggestion.type] ?? Icons.location_on,
                  color: AppColors.text,
                  size: 30,
                ),
                onTap: () {
                  SearchServices.setLocationToSuggestion(suggestion);

                  searchBarFocusNode.requestFocus();
                }));
      },
      // shrinkWrap: true,
      scrollDirection: Axis.vertical,
      itemCount: suggestions.length + 3,
    ));
  }
}

class SearchForLocationWidget extends StatelessWidget {
  const SearchForLocationWidget({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return const Padding(
        padding: EdgeInsets.symmetric(vertical: 50, horizontal: 50),
        child: Column(spacing: 20, children: [
          MyText(
            "Search for a location",
            textAlign: TextAlign.center,
            size: 25,
            fontWeight: FontWeight.w900,
          ),
          MyText(
            "Try searching for the name of a street, a postcode or a landmark'",
            textAlign: TextAlign.center,
            size: 15,
            color: AppColors.secondaryText,
            fontWeight: FontWeight.w600,
            maxlines: 10,
          ),
        ]));
  }
}

class NoLocationResultsWidget extends StatelessWidget {
  const NoLocationResultsWidget(this.query, {super.key});

  final String query;

  @override
  Widget build(BuildContext context) {
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 50, horizontal: 50),
        child: Column(spacing: 20, children: [
          const MyText(
            "No Results Found",
            textAlign: TextAlign.center,
            size: 25,
            fontWeight: FontWeight.w900,
          ),
          MyText(
            "Sorry , we can't seem to find a place called '${query}' ",
            textAlign: TextAlign.center,
            size: 15,
            fontWeight: FontWeight.w700,
            maxlines: 10,
          ),
          const MyText(
            "Try searching for the name of a street, a postcode or a landmark'",
            textAlign: TextAlign.center,
            size: 15,
            color: AppColors.secondaryText,
            fontWeight: FontWeight.w600,
            maxlines: 10,
          ),
        ]));
  }
}

class UserLocationListTileWidget extends StatelessWidget {
  const UserLocationListTileWidget(this.searchBarFocusNode, {super.key});

  final FocusNode searchBarFocusNode;

  @override
  Widget build(BuildContext context) {
    return ListTile(
        title: const MyText(
          "Use Current Location",
          size: 15,
          fontWeight: FontWeight.w600,
        ),
        textColor: AppColors.text,
        leading: const Icon(
          Icons.navigation_rounded,
          color: AppColors.text,
          size: 30,
        ),
        onTap: () async {
          SearchServices.setLocationToPhysicalLocation();

          searchBarFocusNode.requestFocus();
        });
  }
}

class MapLocationListTileWidget extends StatelessWidget {
  const MapLocationListTileWidget(this.searchBarFocusNode, {super.key});

  final FocusNode searchBarFocusNode;

  @override
  Widget build(BuildContext context) {
    return ListTile(
        title: const MyText(
          "Use Map Current Location",
          size: 15,
          fontWeight: FontWeight.w600,
        ),
        textColor: AppColors.text,
        leading: const Icon(
          Icons.navigation_rounded,
          color: AppColors.text,
          size: 30,
        ),
        onTap: () async {
          SearchServices.setLocationToMapLocation();

          searchBarFocusNode.requestFocus();
        });
  }
}

//* Old

class CategoryDropDown extends StatefulWidget {
  const CategoryDropDown({super.key});

  @override
  State<CategoryDropDown> createState() => CategoryDropDownState();
}

class CategoryDropDownState extends State<CategoryDropDown> {
  Map<dynamic, Widget> widgetIcon = {};
  Map<dynamic, Widget> widgetIconSelected = {};
  List<Widget> gridItems = [];
  @override
  void initState() {
    super.initState();

    for (int? itemCategoryIndex in businessIconLookup.keys) {
      if (itemCategoryIndex != null) {
        Widget widget = Image.asset(
          businessIconLookup[itemCategoryIndex]!,
          width: 32,
          height: 32,
        );

        Widget widgetAlt = Image.asset(
          businessIconLookupAlt[itemCategoryIndex]!,
          width: 32,
          height: 32,
        );

        widgetIcon[itemCategoryIndex] = widget;
        widgetIconSelected[itemCategoryIndex] = widgetAlt;
      }

      final itemValue = businessTypeLookup[itemCategoryIndex];

      final bool isChosen =
          SearchServices.categoryIndex.value == itemCategoryIndex;

      Widget itemWidget = const SizedBox();
      if (itemCategoryIndex != null) {
        if (isChosen) {
          itemWidget = widgetIcon[itemCategoryIndex]!;
        } else {
          itemWidget = widgetIconSelected[itemCategoryIndex]!;
        }
      }

      final gridWidget = SizedBox(
        width: 300,
        height: 60,
        child: ElevatedButton(
          onPressed: () {
            SearchServices.categoryIndex.value = itemCategoryIndex;
            Navigator.pop(context);
          },
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 0),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            backgroundColor:
                isChosen ? AppColors.primary : AppColors.background,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              itemWidget,
              MyText(
                itemValue.toString(),
                color: isChosen ? AppColors.background : AppColors.text,
                textAlign: TextAlign.center,
                size: 13,
              ),
            ],
          ),
        ),
      );

      gridItems.add(gridWidget);
    }
  }

  void showOptionPicker() {
    List<Widget> gridItems = [];

    for (int? itemCategoryIndex in businessTypeLookup.keys) {
      final itemValue = businessTypeLookup[itemCategoryIndex];

      final bool isChosen =
          SearchServices.categoryIndex.value == itemCategoryIndex;

      Widget itemWidget = const SizedBox();
      if (itemCategoryIndex != null) {
        if (isChosen) {
          itemWidget = widgetIcon[itemCategoryIndex]!;
        } else {
          itemWidget = widgetIconSelected[itemCategoryIndex]!;
        }
      }

      final gridWidget = SizedBox(
        width: 300,
        height: 60,
        child: ElevatedButton(
          onPressed: () {
            SearchServices.categoryIndex.value = itemCategoryIndex;
            Navigator.pop(context);
          },
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 0),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            backgroundColor:
                isChosen ? AppColors.primary : AppColors.secondaryLeveled,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              itemWidget,
              MyText(
                itemValue.toString(),
                color: isChosen ? AppColors.text : AppColors.secondaryText,
                fontWeight: isChosen ? FontWeight.w700 : FontWeight.w600,
                textAlign: TextAlign.center,
                size: 12,
              ),
            ],
          ),
        ),
      );

      gridItems.add(gridWidget);
    }

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
            insetPadding: const EdgeInsets.all(10),
            backgroundColor: AppColors.leveled,
            child: Padding(
                padding: const EdgeInsets.all(2),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const SizedBox(height: 16),
                  const MyText(
                    "Choose a category",
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                      height: 500,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          const itemWidth = 110.0;

                          final columns =
                              (constraints.maxWidth / itemWidth).floor();

                          return GridView.count(
                            padding: const EdgeInsets.all(10),
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            crossAxisCount: columns,
                            children: gridItems,
                          );
                        },
                      )),
                ])));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
        valueListenable: SearchServices.categoryIndex,
        builder: (_, index, __) {
          return MyButton(
            width: 300,
            height: 45,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
                // crossAxisAlignment: CrossAxisAlignment.center,
                // mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                      width: 200,
                      child: LabelText(
                        businessTypeLookup[SearchServices.categoryIndex.value]
                            .toString(),
                        textAlign: TextAlign.left,
                        color: AppColors.text,
                      )),
                  const SizedBox(width: 25),
                  const Icon(
                    Icons.arrow_drop_down_rounded,
                    size: 50,
                    color: Colors.white,
                  ),
                ]),
            onPressed: () {
              showOptionPicker();
            },
          );
        });
  }
}
