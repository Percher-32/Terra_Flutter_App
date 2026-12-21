import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as map_gl;
import 'package:nextfind/helpers/debug_options.dart';
import 'package:nextfind/services/device_services.dart';
import 'package:nextfind/screens/homepage.dart';
import 'package:nextfind/services/business_services.dart';
import 'package:nextfind/services/user_services.dart';
import 'package:nextfind/widgets/business_widgets.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:nextfind/services/search_services.dart';
import 'package:nextfind/services/lifecycle_services.dart';
import 'package:nextfind/widgets/main_widgets.dart';
import 'package:nextfind/page_moves.dart';
import 'package:nextfind/models/business_models.dart';
import 'package:nextfind/helpers/logger.dart';
import 'package:measure_size_builder/measure_size_builder.dart';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';

import 'package:flutter/services.dart';

import 'package:flutter/scheduler.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

String getRandomString(int length) {
  const chars =
      'AaBbCcDdEeFfGgHhIiJjKkLlMmNnOoPpQqRrSsTtUuVvWwXxYyZz1234567890';
  final rnd = Random.secure();

  return String.fromCharCodes(Iterable.generate(
    length,
    (_) => chars.codeUnitAt(rnd.nextInt(chars.length)),
  ));
}

List<T> getUnion<T>(List<T> list1, List<T> list2) {
  // Spreads both lists into a Set, which automatically drops duplicates, then converts back to a List
  return {...list1, ...list2}.toList();
}

class MapSearchView extends StatefulWidget {
  const MapSearchView({super.key});

  @override
  State<MapSearchView> createState() => _MapSearchViewState();
}

class _MapSearchViewState extends State<MapSearchView>
    with SingleTickerProviderStateMixin {
  late bool _lockCamera;
  late ValueNotifier<bool> cameraIsAtUserLocation;
  late bool initComplete;

  late bool userSourceAdded;

  late bool sourceAddedAlready;

  late bool preRegisteredIcons;

  late final DraggableScrollableController sheetController;

  late ScrollController innerSheetController;

  late bool userIconZoomedIn;

  late bool focusedOnMarker;

  late bool businessZoomedIn;

  late double cameraZoomAfterSearch;

  late ValueNotifier<bool> canDoReSearch;

  late final ValueNotifier<bool> isLoading;

  late bool mapReady;

  late final Map<String, GlobalKey> thumbnailKeys;

  double? fullScreenHeight;

  @override
  void initState() {
    initComplete = false;
    mapReady = false;
    sourceAddedAlready = false;
    userSourceAdded = false;
    canDoReSearch = ValueNotifier(false);
    userIconZoomedIn = false;
    businessZoomedIn = false;
    cameraZoomAfterSearch = 13;
    _lockCamera = false;
    preRegisteredIcons = false;
    focusedOnMarker = false;

    isLoading = ValueNotifier(false);
    cameraIsAtUserLocation = ValueNotifier(false);
    sheetController = DraggableScrollableController();
    innerSheetController = ScrollController();
    thumbnailKeys = {};

    super.initState();

    mapReady = false;

    SearchPageGlobals.runSearchTrigger.addListener(_onSearchTriggered);
    SearchPageGlobals.reloadMap();

    initComplete = true;
  }

  Future<void> _showPoints(List<List<double>> points,
      {Duration duration = const Duration(milliseconds: 450)}) async {
    if (!mapReady) return;

    if (points.length == 1) {
      await SearchPageGlobals.mapController?.animateCamera(
        map_gl.CameraUpdate.newLatLngZoom(
            map_gl.LatLng(points.first[0], points.first[1]), 14),
        duration: const Duration(milliseconds: 400),
      );
      return;
    }

    double minLat = points.first[0];
    double maxLat = points.first[0];
    double minLng = points.first[1];
    double maxLng = points.first[1];

    for (List<double> point in points) {
      if (point[0] < minLat) minLat = point[0];
      if (point[0] > maxLat) maxLat = point[0];
      if (point[1] < minLng) minLng = point[1];
      if (point[1] > maxLng) maxLng = point[1];
    }

    final bounds = map_gl.LatLngBounds(
      southwest: map_gl.LatLng(minLat, minLng),
      northeast: map_gl.LatLng(maxLat, maxLng),
    );

    if (!mapReady) return;

    final completed = await SearchPageGlobals.mapController?.animateCamera(
      map_gl.CameraUpdate.newLatLngBounds(
        bounds,
        left: 100,
        top: 40,
        right: 100,
        bottom: 48,
      ),
      duration: duration,
    );

    if (completed == null) return;

    final map_gl.CameraPosition? resolved =
        await SearchPageGlobals.mapController?.queryCameraPosition();

    cameraZoomAfterSearch = resolved?.zoom ?? 13;
  }

  Future<void> _onSearchTriggered() async {
    if (!mapReady || !mounted || isLoading.value) return;
    isLoading.value = true;
    canDoReSearch.value = false;
    cameraIsAtUserLocation.value = false;
    await SearchPageGlobals.runSearchApiCall();
    if (!mounted) return;

    SearchPageGlobals.reloadUserPosition();
    await _updateBusinessIconPotisions();
    if (!mounted) return;
    isLoading.value = false;

    await _showPoints(
      SearchPageGlobals.miniBusinessLocations.value
          .map((miniBusinessLocation) => miniBusinessLocation.location)
          .toList(),
      duration: const Duration(seconds: 2),
    );
  }

  GlobalKey _keyFor(String locationId) {
    return thumbnailKeys.putIfAbsent(
      locationId,
      () => GlobalKey(debugLabel: locationId),
    );
  }

  Future<Uint8List?> loadAndRegisterWidgetIcon(
    BuildContext context,
    Widget widget,
    String customId,
  ) async {
    final GlobalKey repaintKey = GlobalKey();

    // 1. Temporarily mount the widget off-screen so Flutter can layout & paint it
    late OverlayEntry overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        left: -9999,
        top: -9999,
        child: Material(
          color: Colors.transparent,
          child: RepaintBoundary(
            key: repaintKey,
            child: widget,
          ),
        ),
      ),
    );

    Overlay.of(context).insert(overlayEntry);

    // Wait for the next frame so the widget is fully rendered
    await SchedulerBinding.instance.endOfFrame;
    await Future.delayed(const Duration(milliseconds: 20));

    try {
      // 1. Ensure context is valid before starting
      final BuildContext? initialContext = repaintKey.currentContext;
      if (initialContext == null || !initialContext.mounted) {
        return null;
      }

      // 2. Wait for the current frame to completely finish painting
      // This guarantees `debugNeedsPaint` is false before we call toImage()
      await WidgetsBinding.instance.endOfFrame;

      // 3. Re-verify the context and mounted state after the await gap
      final BuildContext? context = repaintKey.currentContext;
      if (context == null || !context.mounted) {
        return null;
      }

      // Double-check map state before doing expensive image processing
      if (!mapReady ||
          SearchPageGlobals.mapMode.value == MainSearchPageMode.list) {
        return null;
      }

      final RenderRepaintBoundary? boundary =
          context.findRenderObject() as RenderRepaintBoundary?;

      if (boundary != null && boundary.debugNeedsPaint == false) {
        final ui.Image image = await boundary.toImage(pixelRatio: 2.0);

        // Final mounted check after the image encoding gap
        if (!context.mounted) return null;

        final ByteData? byteData =
            await image.toByteData(format: ui.ImageByteFormat.png);
        final Uint8List? imageList = byteData?.buffer.asUint8List();

        if (imageList != null) {
          if (!mapReady ||
              SearchPageGlobals.mapMode.value == MainSearchPageMode.list) {
            return null;
          }

          // 4. Register it into MapLibre's style memory
          await SearchPageGlobals.mapController?.addImage(customId, imageList);
          return imageList;
        }
      }
    } finally {
      // 5. Always remove the temporary overlay entry when finished
      try {
        overlayEntry.remove();
      } catch (_) {
        // Ignore if it was already cleaned up
      }
    }
    return null;
  }

  @override
  void dispose() {
    SearchPageGlobals.runSearchTrigger.removeListener(_onSearchTriggered);
    mapReady = false;
    sheetController.dispose();
    super.dispose();
  }

  Future<Uint8List> registerImageToMap(
      String assetPath, String customID) async {
    final ByteData byteData = await rootBundle.load(assetPath);

    final Uint8List uint8List = byteData.buffer.asUint8List();

    SearchPageGlobals.mapController?.addImage(customID, uint8List);

    return uint8List;
  }

  String _getIconIdForType(
      {required int type, required bool verified, bool alt = false}) {
    if (!alt && verified) {
      return "BUSINESSMARKER$type";
    } else if (!alt && !verified) {
      return "BUSINESSMARKER${type}UNVERIF";
    } else if (alt && verified) {
      return "BUSINESSMARKER${type}ALT";
    } else {
      return "BUSINESSMARKER${type}ALTUNVERIF";
    }
  }

  String _getIconIdForMiniBusinessLocation(
      MiniBusinessLocation miniBusinessLocation) {
    return _getIconIdForType(
        type: miniBusinessLocation.type,
        verified: miniBusinessLocation.verified,
        alt: SearchPageGlobals.chosenBusinessLocation?.locationId ==
            miniBusinessLocation.locationId);
  }

  ///* Pre register all the combinations for types
  Future<void> preRegisterAllIconImages() async {
    if (!mounted ||
        SearchPageGlobals.mapMode.value == MainSearchPageMode.list ||
        !mapReady) {
      return;
    }

    if (preRegisteredIcons) return;
    for (int? type in businessTypeLookup.keys) {
      if (type == null) {
        continue;
      }
      if (!mounted ||
          SearchPageGlobals.mapMode.value == MainSearchPageMode.list ||
          !mapReady) {
        return;
      }

      //LOAD THE BASE ICON
      await loadAndRegisterWidgetIcon(
          context,
          BusinessMarker(
            businessType: type,
            verified: true,
            alt: false,
          ),
          _getIconIdForType(type: type, verified: true));
      if (!mounted ||
          SearchPageGlobals.mapMode.value == MainSearchPageMode.list ||
          !mapReady) {
        return;
      }

      //LOAD THE UNVERIF ICON
      await loadAndRegisterWidgetIcon(
          context,
          BusinessMarker(
            businessType: type,
            verified: false,
            alt: false,
          ),
          _getIconIdForType(type: type, verified: false));
      if (!mounted ||
          SearchPageGlobals.mapMode.value == MainSearchPageMode.list ||
          !mapReady) {
        return;
      }

      //LOAD THE ALT ICON
      await loadAndRegisterWidgetIcon(
          context,
          BusinessMarker(
            businessType: type,
            verified: true,
            alt: true,
          ),
          _getIconIdForType(type: type, verified: true, alt: true));
      if (!mounted ||
          SearchPageGlobals.mapMode.value == MainSearchPageMode.list ||
          !mapReady) {
        return;
      }

      //LOAD THE ALT & UNVERIF ICON
      await loadAndRegisterWidgetIcon(
          context,
          BusinessMarker(
            businessType: type,
            verified: false,
            alt: true,
          ),
          _getIconIdForType(type: type, verified: false, alt: true));
    }
    preRegisteredIcons = true;
  }

  ///* This function removes all the previous icons and adds new ones.
  Future<void> _updateBusinessIconPotisions() async {
    if (!mapReady) return;
    final initialSourceAddedAlready = sourceAddedAlready;

    await SearchPageGlobals.mapController?.clearSymbols();
    int index = 0;

    List<Map> features = [];
    final miniBusinessLocations = SearchPageGlobals.miniBusinessLocations.value;

    await preRegisterAllIconImages();
    for (MiniBusinessLocation miniBusinessLocation in miniBusinessLocations) {
      final String iconId =
          _getIconIdForMiniBusinessLocation(miniBusinessLocation);

      final feature = {
        "type": "Feature",
        "geometry": {
          "type": "Point",
          "coordinates": [
            miniBusinessLocation.location[1],
            miniBusinessLocation.location[0]
          ]
        },
        "properties": {
          "iconId": iconId,
          "rating": miniBusinessLocation.averageRating!.toStringAsFixed(1),
          "numRatings": miniBusinessLocation.numRatings,
          "name": miniBusinessLocation.name,
          "index": index,
          "inverse_index": 0 - index
        }
      };

      features.add(feature);
      index += 1;
    }

    final geoJsonData = {"type": "FeatureCollection", "features": features};

    // try {
    if (initialSourceAddedAlready &&
        !NextfindDebugOptions.remakeMapLibreLayer) {
      await SearchPageGlobals.mapController!
          .setGeoJsonSource("business_markers_source", geoJsonData);
      await SearchPageGlobals.mapController!
          .setGeoJsonSource("business_markers_source_mini_icons", geoJsonData);
    } else {
      if (!mounted) return;
      await loadAndRegisterWidgetIcon(
          context,
          Container(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: AppColors.redHighlight),
            width: 20,
            height: 20,
          ),
          "mini_icon");

      if (!initialSourceAddedAlready) {
        await SearchPageGlobals.mapController!.addSource(
          "business_markers_source",
          map_gl.GeojsonSourceProperties(
            data: geoJsonData,
            // cluster: true,
            // clusterRadius: 10,
            // clusterProperties: {
            //   "min_index": [
            //     [
            //       'min',
            //       ['accumulated'],
            //       ['get', 'min_index']
            //     ],
            //     ['get', 'index']
            //   ],
            // },
          ),
        );

        await SearchPageGlobals.mapController!.addSource(
          "business_markers_source_mini_icons",
          map_gl.GeojsonSourceProperties(
            data: geoJsonData,
          ),
        );

        SearchPageGlobals.mapController!.onFeatureTapped
            .add((point, coordinates, id, layerId, annotation) async {
          await onBusinessMarkerTapped(
              point, coordinates, id, layerId, annotation);
        });
        sourceAddedAlready = true;
      } else {
        await SearchPageGlobals.mapController!
            .setGeoJsonSource("business_markers_source", geoJsonData);
        await SearchPageGlobals.mapController!.setGeoJsonSource(
            "business_markers_source_mini_icons", geoJsonData);
      }
    }

    //* Delete Old Layers

    if (NextfindDebugOptions.remakeMapLibreLayer) {
      try {
        await SearchPageGlobals.mapController!.removeLayer("mini_icons_layer");

        await SearchPageGlobals.mapController!
            .removeLayer("unique_markers_layer");
      } catch (e) {
        // Safely catches the error if the layer is already gone
        log.i("Ignored missing layer error: $e");
      }
    }

    //* Add Layers
    if (!initialSourceAddedAlready ||
        NextfindDebugOptions.remakeMapLibreLayer) {
      //* Tiny Dots
      await SearchPageGlobals.mapController!.addSymbolLayer(
        "business_markers_source_mini_icons",
        "mini_icons_layer",
        belowLayerId: "user_marker_layer",
        const map_gl.SymbolLayerProperties(
            iconImage: ['get', 'iconId'],
            iconSize: 1,
            iconOffset: [0, 0],
            iconAllowOverlap: true,
            textAllowOverlap: false),
      );
      //* Main Icons
      await SearchPageGlobals.mapController!.addSymbolLayer(
        "business_markers_source",
        "unique_markers_layer",
        belowLayerId: "user_marker_layer",
        filter: [
          '!',
          ['has', 'point_count']
        ],
        map_gl.SymbolLayerProperties(
          textField: ['get', 'name'],
          textJustify: 'left',
          textSize: 12,
          textAnchor: 'left',
          textOffset: [2.3, 0.25],
          textHaloColor: AppColors.background.toHexStringRGB(),
          textHaloWidth: 1.5,
          textHaloBlur: 0.5,
          textFont: ['Open Sans Bold', 'Arial Unicode MS Regular'],
          textColor: AppColors.text.toHexStringRGB(),
          iconImage: ['get', 'iconId'],
          iconSize: 1, // 4. Size scaling
          iconAllowOverlap: false,
          textOptional: false,
          textAllowOverlap: false,
          symbolSortKey: ['get', 'index'],
          // iconAllowOverlap:
          //     true,
        ),
      );
    }
  }

  Future<void> onBusinessMarkerTapped(
      Point<double> point,
      map_gl.LatLng coordinates,
      String id,
      String layerId,
      map_gl.Annotation? annotation) async {
    final List? features = await SearchPageGlobals.mapController
        ?.queryRenderedFeatures(
            point, ["mini_icons_layer", "unique_markers_layer"], null);

    if (features != null && features.isNotEmpty) {
      final Map<String, dynamic> properties =
          features.first["properties"] as Map<String, dynamic>;

      bool isCluster = properties['cluster'] == true ||
          properties.containsKey('point_count');

      late int chosenIndex;
      if (isCluster) {
        chosenIndex = (properties["min_index"] as double).toInt();
      } else {
        chosenIndex = properties["index"].runtimeType == int
            ? properties["index"]
            : (properties["index"] as double).toInt();
      }

      final selectedMiniBusinessLocation =
          SearchPageGlobals.miniBusinessLocations.value[chosenIndex];

      bool willUpdatePositions = false;
      if (SearchPageGlobals.chosenBusinessLocation?.locationId !=
          selectedMiniBusinessLocation.locationId) {
        businessZoomedIn = false;
        willUpdatePositions = true;
      }

      SearchPageGlobals.setChosenBusinessLocation(selectedMiniBusinessLocation,
          zoom: businessZoomedIn
              ? 16
              : (cameraZoomAfterSearch *
                  (layerId == "mini_icons_layer" ? 1.3 : 1.1)),
          duration: businessZoomedIn
              ? const Duration(milliseconds: 800)
              : const Duration(milliseconds: 800));

      if (willUpdatePositions) {
        await _updateBusinessIconPotisions();
      }
      businessZoomedIn = !businessZoomedIn;
      focusedOnMarker = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!initComplete) {
      return const SizedBox();
    }

    fullScreenHeight ??= View.of(context).physicalSize.height /
        View.of(context).devicePixelRatio;
    final double screenHeight = MediaQuery.of(context).size.height;
    final double screenWidth = MediaQuery.of(context).size.height;
    const double targetPixels = 80.0;
    final double exactFraction = targetPixels / screenHeight;

    return Stack(alignment: AlignmentGeometry.center, children: [
      Positioned.fill(
          child: map_gl.MapLibreMap(
        attributionButtonPosition: map_gl.AttributionButtonPosition.bottomLeft,
        myLocationEnabled: true,
        // 2. Offset the attribution button from that corner (x, y in logical pixels)
        attributionButtonMargins: const Point(16, 100),

        onUserLocationUpdated: (location) {
          UserService.userLocation = [
            location.position.latitude,
            location.position.longitude
          ];
          cameraIsAtUserLocation.value = !cameraIsAtUserLocation.value;
          cameraIsAtUserLocation.value = !cameraIsAtUserLocation.value;
        },

        // 3. Offset the MapLibre logo from the bottom-left corner (x, y)
        logoViewMargins: const Point(16, 48),
        styleString:
            "https://api.maptiler.com/maps/01a196d6-bda3-74d5-b701-fd441b3d6892/style.json?key=6qbiNDxrdNlr98KHQ1F9",
        initialCameraPosition: map_gl.CameraPosition(
          target:
              //Use the user position or the chosen location to start of with
              SearchPageGlobals.chosenBusinessLocation != null
                  ? map_gl.LatLng(
                      SearchPageGlobals.chosenBusinessLocation!.location[0],
                      SearchPageGlobals.chosenBusinessLocation!.location[1],
                    )
                  : map_gl.LatLng(51.5074 + 0.006, -0.1278),
          tilt: 0,
          zoom: 16,
        ),
        trackCameraPosition: true,
        compassEnabled: false,
        compassViewPosition: map_gl.CompassViewPosition.topRight,
        // Uses a Point(x, y) for margins instead of EdgeInsets
        compassViewMargins: const Point(16.0, 100.0),

        onCameraMoveStarted: (reason) async {
          if (reason == map_gl.CameraMoveReason.gesture) {
            businessZoomedIn = false;
            cameraIsAtUserLocation.value = false;
            canDoReSearch.value = true;
            userIconZoomedIn = false;
            if (focusedOnMarker) {
              SearchPageGlobals.chosenBusinessLocation = null;
              await _updateBusinessIconPotisions();
              focusedOnMarker = false;
            }
            await innerSheetController.animateTo(
              0,
              duration: const Duration(milliseconds: 100),
              curve: Curves.easeOut,
            );
            await sheetController.animateTo(
              0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
            );
          }
        },
        onMapCreated: (controller) async {
          mapReady = false;
          SearchPageGlobals.mapController = controller;
        },
        onStyleLoadedCallback: () async {
          if (!lifecycle.isPaused) {
            mapReady = true;
            SearchPageGlobals.reloadUserPosition();
            SearchPageGlobals.reloadMap();
          }
        },

        // compassEnabled: false,
      )),
      Positioned(
          top: 110,
          right: 10,
          child: ValueListenableBuilder(
              valueListenable: cameraIsAtUserLocation,
              builder: (_, __, ___) {
                if (UserService.userLocation == null) {
                  return const SizedBox();
                }
                IconData icon = Icons.location_searching_rounded;
                if (cameraIsAtUserLocation.value) {
                  icon = Icons.my_location_rounded;
                }
                return IconButton(
                  icon: Icon(icon, size: 25, applyTextScaling: true),
                  color: AppColors.text,
                  highlightColor: AppColors.leveled,
                  splashColor: AppColors.leveled,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.barelyLeveled,
                    padding: const EdgeInsets.all(10),
                    foregroundColor: AppColors.text,
                  ),
                  onPressed: () {
                    if (cameraIsAtUserLocation.value) {
                      if (userIconZoomedIn) {
                        userIconZoomedIn = false;
                        SearchPageGlobals.changeMapLocation(
                            UserService.userLocation!,
                            duration: Duration(seconds: 1),
                            zoom: 13);
                      } else {
                        userIconZoomedIn = true;
                        SearchPageGlobals.changeMapLocation(
                            UserService.userLocation!,
                            duration: Duration(seconds: 1),
                            zoom: 15);
                      }
                    } else {
                      canDoReSearch.value = true;
                      userIconZoomedIn = false;
                      cameraIsAtUserLocation.value = true;
                      SearchPageGlobals.changeMapLocation(
                          UserService.userLocation!,
                          duration: Duration(seconds: 1),
                          zoom: 11);
                    }
                  },
                );
              })),
      Positioned(
          top: 110,
          // right: screenWidth / 100,
          child: ValueListenableBuilder(
              valueListenable: canDoReSearch,
              builder: (_, __, ___) {
                if (!canDoReSearch.value) {
                  return const SizedBox();
                }
                return Material(
                    color: AppColors.barelyLeveled,
                    borderRadius: BorderRadius.circular(10),
                    clipBehavior: Clip.hardEdge,
                    child: InkWell(
                        splashColor: AppColors.primary,
                        highlightColor: AppColors.primary,
                        onTap: () async {
                          final map_gl.CameraPosition? position =
                              await SearchPageGlobals.mapController
                                  ?.queryCameraPosition();
                          if (position == null) return;

                          final map_gl.LatLngBounds? bounds =
                              await SearchPageGlobals.mapController
                                  ?.getVisibleRegion();

                          if (bounds == null) return;

                          final southWest = bounds.southwest;
                          final northEast = bounds.northeast;

                          final longtitudeRange =
                              northEast.longitude - southWest.longitude;

                          final latitudeRange =
                              northEast.latitude - southWest.latitude;

                          final range = max(longtitudeRange, latitudeRange);

                          SearchPageGlobals.reloadMap(location: [
                            position.target.latitude,
                            position.target.longitude
                          ], radius: range);
                        },
                        child: const Padding(
                            padding: EdgeInsetsGeometry.symmetric(
                                horizontal: 15, vertical: 10),
                            child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  MyText(
                                    "Search This Area",
                                    size: 18,
                                    fontWeight: FontWeight(650),
                                    color: AppColors.text,
                                  ),
                                  SizedBox(width: 5),
                                  Icon(
                                    Icons.search,
                                    weight: 10,
                                    fontWeight: FontWeight(600),
                                    size: 25,
                                    color: AppColors.text,
                                  ),
                                ]))));
              })),
      DraggableScrollableSheet(
        initialChildSize: exactFraction,
        minChildSize: exactFraction,
        maxChildSize: 1,
        snap: true,
        controller: sheetController,
        snapSizes: [exactFraction, 1],
        shouldCloseOnMinExtent: false,
        builder: (BuildContext context, ScrollController scrollController) {
          innerSheetController = scrollController;
          return ValueListenableBuilder(
              valueListenable: SearchPageGlobals.miniBusinessLocations,
              builder: (_, locations, ___) {
                final Widget container = Container(
                  decoration: const BoxDecoration(
                    color: AppColors.barelyLeveled,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(16)),
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    controller:
                        scrollController, // This makes the sheet draggable!
                    itemCount: locations.length + 3,
                    separatorBuilder: (context, index) {
                      return SizedBox(
                        height: index == 0 || index == 1
                            ? 0
                            : index == 2
                                ? 10
                                : 40,
                      );
                    },
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return ListenableBuilder(
                            listenable: sheetController,
                            builder: (BuildContext context, __) {
                              final double fadeValue =
                                  ((sheetController.size - 0.5) * 3)
                                      .clamp(0, 1)
                                      .toDouble();
                              final double eased = fadeValue;
                              return GestureDetector(
                                  onTap: () async {
                                    if (fadeValue < 0.5) {
                                      await sheetController.animateTo(1,
                                          duration: Duration(milliseconds: 200),
                                          curve: Curves.easeOut);
                                    }
                                  },
                                  child: Opacity(
                                      opacity: 1 - eased,
                                      child: Expanded(
                                          child: Center(
                                        child: Container(
                                          margin: const EdgeInsets.symmetric(
                                              vertical: 12.0),
                                          width: 48.0,
                                          height: 5.0,
                                          decoration: BoxDecoration(
                                            color: Colors.grey[400],
                                            borderRadius:
                                                BorderRadius.circular(2.5),
                                          ),
                                        ),
                                      ))));
                            });
                      }
                      if (index == 1) {
                        return ListenableBuilder(
                            listenable: sheetController,
                            builder: (BuildContext context, __) {
                              final double fadeValue =
                                  ((sheetController.size - 0.5) * 1)
                                      .clamp(0, 1)
                                      .toDouble();
                              final double eased =
                                  Curves.easeInOut.transform(fadeValue);
                              return SizedBox(
                                height: eased * 300,
                              );
                            });
                      }
                      if (index == 2) {
                        return ListenableBuilder(
                          listenable: sheetController,
                          builder: (BuildContext context, __) {
                            final double fadeValue =
                                ((sheetController.size - 0.1) * 3)
                                    .clamp(0, 1)
                                    .toDouble();
                            final double eased =
                                Curves.easeInOut.transform(fadeValue);
                            return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () async {
                                  if (fadeValue < 0.5) {
                                    await sheetController.animateTo(1,
                                        duration:
                                            const Duration(milliseconds: 200),
                                        curve: Curves.easeOut);
                                  }
                                },
                                child: SizedBox(
                                    height: 40,
                                    child: Stack(
                                        alignment: AlignmentGeometry.topCenter,
                                        children: [
                                          Opacity(
                                              opacity: eased,
                                              child: const MyText(
                                                "Rankings",
                                                size: 17,
                                                textAlign: TextAlign.center,
                                                fontWeight: FontWeight.w800,
                                              )),
                                          Opacity(
                                              opacity: 1 - eased,
                                              child: const MyText(
                                                "Tap to open List View",
                                                size: 20,
                                                textAlign: TextAlign.center,
                                                fontWeight: FontWeight.w800,
                                              )),
                                        ])));
                          },
                        );
                      }
                      MiniBusinessLocation minibusinessLocation =
                          locations[index - 3];

                      final businessThumbnail = BusinessLocationMiniThumbnail(
                          key: _keyFor(minibusinessLocation.locationId),
                          locationId: minibusinessLocation.locationId);

                      return Center(child: businessThumbnail);
                    },
                  ),
                );

                return container;
              });
        },
      ),
      ListenableBuilder(
          listenable: sheetController,
          builder: (BuildContext context, __) {
            if (!sheetController.isAttached) {
              return const SizedBox();
            }
            final double fadeValue =
                ((sheetController.size - 0.5) * 2).clamp(0, 1).toDouble();
            return Positioned(
              top: 0,
              child: Opacity(
                  opacity: fadeValue,
                  child: Column(children: [
                    Container(
                      height: 50,
                      width: MediaQuery.of(context).size.width,
                      color: AppColors.background,
                    ),
                    SizedBox(
                        height: 130,
                        width: MediaQuery.of(context).size.width,
                        child: const IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                                gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                  AppColors.background,
                                  Colors.transparent,
                                ],
                                    stops: [
                                  0,
                                  1
                                ])),
                          ),
                        ))
                  ])),
            );
          }),
      Positioned(
        top: 50,
        child: SizedBox(
            width: MediaQuery.of(context).size.width,
            child: const MySearchBar(tag: "mapviewtag")),
      ),
      ListenableBuilder(
          listenable: sheetController,
          builder: (BuildContext context, __) {
            if (!sheetController.isAttached) {
              return SizedBox();
            }
            final double fadeValue =
                ((sheetController.size - 0.5) * 2).clamp(0, 1).toDouble();
            final double eased = fadeValue;
            return Positioned(
              bottom: eased * 30,
              child: Opacity(
                  opacity: eased,
                  child: IgnorePointer(
                      ignoring: eased < 0.8,
                      child: Material(
                          color: AppColors.secondaryLeveled,
                          borderRadius: BorderRadius.circular(10),
                          clipBehavior: Clip.hardEdge,
                          child: InkWell(
                              splashColor: AppColors.primary,
                              highlightColor: AppColors.primary,
                              onTap: () {
                                sheetController.animateTo(0,
                                    duration: const Duration(milliseconds: 200),
                                    curve: Curves.easeOut);
                                innerSheetController.animateTo(0,
                                    duration: const Duration(milliseconds: 200),
                                    curve: Curves.easeOut);
                                // scrollController.(0,
                                //     duration: Duration(milliseconds: 200),
                                //     curve: Curves.easeOut);
                              },
                              child: const Padding(
                                  padding: EdgeInsetsGeometry.symmetric(
                                      horizontal: 20, vertical: 10),
                                  child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        MyText(
                                          "Switch To Map View",
                                          size: 20,
                                          color: AppColors.paleText,
                                        ),
                                        SizedBox(width: 10),
                                        Icon(
                                          Icons.map_rounded,
                                          size: 30,
                                          color: AppColors.paleText,
                                        )
                                      ])))))),
            );
          }),
      ListenableBuilder(
          listenable: sheetController,
          builder: (BuildContext context, __) {
            if (!sheetController.isAttached) {
              return SizedBox();
            }

            final double fadeValue = ((1 - (sheetController.size + 0.5)) * 2.5)
                .clamp(0, 1)
                .toDouble();

            final double eased = fadeValue;

            return Positioned(
                bottom: 60 +
                    (sheetController.sizeToPixels(sheetController.size)) / 2,
                child: Opacity(
                  opacity: eased,
                  child: IgnorePointer(
                      ignoring: eased < 0.8, child: const SizedBox()),
                ));
          }),
      // const Positioned(
      //     child: BusinessMarker(
      //   businessType: 0,
      //   verified: false,
      //   alt: false,
      // )),
      ValueListenableBuilder<bool>(
        valueListenable: isLoading,
        builder: (_, choosing, __) {
          if (!choosing) {
            return const SizedBox();
          }

          return const Center(
              child: SizedBox(
            width: 200,
            height: 200,
            child: CircularProgressIndicator(
              strokeWidth: 14,
              color: AppColors.text,
            ),
          ));
        },
      ),
    ]);
  }
}

class BusinessMarker extends StatelessWidget {
  const BusinessMarker({
    super.key,
    required this.businessType,
    required this.verified,
    this.rating = 9.7,
    this.alt = false,
  });

  final int businessType;
  final bool verified;
  final bool alt;
  final double rating;

  @override
  Widget build(BuildContext context) {
    final myalt = !alt;

    String iconPath = (myalt
            ? businessIconLookupAlt[businessType]
            : businessIconLookup[businessType]) ??
        "assets/icons/svg_logo.png";

    Widget veriBadge = verified
        ? const SizedBox.shrink()
        : Image.asset("assets/icons/business_icons/unverified_badge_mini.png",
            width: 15, height: 15);

    final Widget businessMarkerMain = SizedBox(
        width: 58 + 20,
        height: 35,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: AlignmentGeometry.center,
          children: [
            Positioned(
                left: 0,
                bottom: 0,
                child: Container(
                  height: 30,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: myalt ? AppColors.primary : AppColors.redHighlight,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 5,
                        spreadRadius: 1,
                        offset: const Offset(0, 0),
                      ),
                    ],
                  ),
                  child: Row(children: [
                    Image.asset(
                      iconPath,
                      width: 30,
                      height: 30,
                      cacheWidth: 64,
                      cacheHeight: 64,
                    ),
                    const SizedBox(width: 5),
                    MyText(
                      rating.toString(),
                      size: 15,
                      color: myalt ? AppColors.text : AppColors.text,
                      fontWeight: FontWeight.w700,
                    ),
                    const SizedBox(width: 10),
                  ]),
                )),
            Positioned(left: 20, bottom: 0, child: veriBadge),
          ],
        ));

    return businessMarkerMain;
  }
}
