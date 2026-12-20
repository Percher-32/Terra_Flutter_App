import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as map_gl;
import 'package:nextfind/helpers/debug_options.dart';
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

  late ValueNotifier<bool> canDoReSearch;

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
    _lockCamera = false;
    preRegisteredIcons = false;
    focusedOnMarker = false;

    cameraIsAtUserLocation = ValueNotifier(false);
    sheetController = DraggableScrollableController();
    innerSheetController = ScrollController();
    thumbnailKeys = {};

    super.initState();

    if (SearchServices.locationTextController.text == "Current Location") {
      SearchServices.setLocationToPhysicalLocation().then((result) {});
    }

    mapReady = false;

    SearchPageGlobals.runSearchTrigger.addListener(_onSearchTriggered);

    SearchPageGlobals.reloadUserPositionTrigger
        .addListener(_onUserUpdateTriggered);

    initComplete = true;
    SearchPageGlobals.isLoading.value = false;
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
    await SearchPageGlobals.mapController?.animateCamera(
      map_gl.CameraUpdate.newLatLngBounds(
        bounds,
        left: 48,
        top: 80,
        right: 48,
        bottom: 48,
      ),
      duration: duration,
    );
  }

  Future<void> _onUserUpdateTriggered() async {
    if (!mapReady) return;
    await _updateUserPointPosition(UserService.userLocation);
  }

  Future<void> _onSearchTriggered() async {
    if (!mapReady || !mounted) return;
    canDoReSearch.value = false;
    await SearchPageGlobals.runSearchApiCall();
    if (!mounted) return;

    SearchPageGlobals.reloadUserPosition();
    await _updateBusinessIconPotisions();
    if (!mounted) return;

    await _showPoints(
      SearchPageGlobals.miniBusinessLocations.value
          .map((miniBusinessLocation) => miniBusinessLocation.location)
          .toList(),
      duration: const Duration(seconds: 2),
    );

    // SearchPageGlobals.changeMapLocation(
    //     SearchPageGlobals.miniBusinessLocations.value.isNotEmpty
    //         ? SearchPageGlobals.miniBusinessLocations.value[0].location
    //         : UserService.userLocation,
    //     duration: const Duration(seconds: 2),
    //     zoom: 12);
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
    SearchPageGlobals.runSearchTrigger.removeListener(_onUserUpdateTriggered);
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

  /// *This function removes the previous user icon from the app and adds a new one at <b>newLocation</b>
  Future<void> _updateUserPointPosition(List<double> newLocation) async {
    if (SearchPageGlobals.isLoading.value) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      SearchPageGlobals.isLoading.value = true;
    });
    final List features = [
      {
        "type": "Feature",
        "geometry": {
          "type": "Point",
          "coordinates": [newLocation[1], newLocation[0]]
        }
      }
    ];

    final geoJsonData = {"type": "FeatureCollection", "features": features};
    if (!mounted) return;
    if (!userSourceAdded || NextfindDebugOptions.remakeUserIcon) {
      await loadAndRegisterWidgetIcon(
          context,
          Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white,
                width: 1.5,
              ),
            ),
          ),
          "user_marker");
    }

    if (userSourceAdded) {
      await SearchPageGlobals.mapController!
          .setGeoJsonSource("user_marker_source", geoJsonData);
    } else {
      userSourceAdded = true;
      await SearchPageGlobals.mapController?.addSource(
        "user_marker_source",
        map_gl.GeojsonSourceProperties(
          data: geoJsonData,
          cluster: false,
        ),
      );

      await SearchPageGlobals.mapController?.addLayer(
        "user_marker_source",
        "user_marker_layer",
        const map_gl.SymbolLayerProperties(
          iconImage: "user_marker",
          iconSize: kIsWeb ? 1 : 2.0,
          iconAllowOverlap: true,
          iconIgnorePlacement: true,
        ),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      SearchPageGlobals.isLoading.value = false;
    });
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
    if (!mapReady || SearchPageGlobals.isLoading.value) return;

    SearchPageGlobals.isLoading.value = true;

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
          "index": index
        }
      };

      features.add(feature);
      index += 1;
    }

    final geoJsonData = {"type": "FeatureCollection", "features": features};

    // try {
    if (sourceAddedAlready && !NextfindDebugOptions.remakeMapLibreLayer) {
      await SearchPageGlobals.mapController!
          .setGeoJsonSource("business_markers_source", geoJsonData);
      await SearchPageGlobals.mapController!
          .setGeoJsonSource("business_markers_source_mini_icons", geoJsonData);

      SearchPageGlobals.isLoading.value = false;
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

      if (!sourceAddedAlready) {
        await SearchPageGlobals.mapController!.addSource(
          "business_markers_source",
          map_gl.GeojsonSourceProperties(
            data: geoJsonData,
            cluster: true,
            clusterRadius: 10,
            clusterProperties: {
              "min_index": [
                [
                  'min',
                  ['accumulated'],
                  ['get', 'min_index']
                ],
                ['get', 'index']
              ],
            },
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
    if (!sourceAddedAlready || NextfindDebugOptions.remakeMapLibreLayer) {
      //* Tiny Dots
      await SearchPageGlobals.mapController!.addSymbolLayer(
        "business_markers_source_mini_icons",
        "mini_icons_layer",
        belowLayerId: "user_marker_layer",
        const map_gl.SymbolLayerProperties(
          iconImage: "mini_icon",
          iconSize: kIsWeb ? 1 / 2 : 1,
          iconOffset: [-10, 5],
          iconAllowOverlap: true,
        ),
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
          textField: [
            'concat',
            ['get', 'name'],
            "\n ",
            ["get", "rating"],
            " (",
            ['get', 'numRatings'],
            ")",
          ],
          textJustify: 'left',
          textSize: 12,
          textAnchor: 'left',
          textOffset: [1.2, 0.5],
          textFont: ['Open Sans Bold', 'Arial Unicode MS Regular'],
          textColor: AppColors.text.toHexStringRGB(),
          iconImage: ['get', 'iconId'],
          iconSize: kIsWeb ? 1.2 / 2 : 1.2, // 4. Size scaling
          textAllowOverlap: true,
          symbolSortKey: ['get', 'index'],
          // iconAllowOverlap:
          //     true,
        ),
      );
    }
    // } catch (e) {
    // log.e(e);
    // showErrorMessage(context, e.toString());
    // mapReady = false;
    // } finally {
    SearchPageGlobals.isLoading.value = false;
    sourceAddedAlready = true;
    // }
  }

  Future<void> onBusinessMarkerTapped(
      Point<double> point,
      map_gl.LatLng coordinates,
      String id,
      String layerId,
      map_gl.Annotation? annotation) async {
    final List? features = await SearchPageGlobals.mapController
        ?.queryRenderedFeatures(
            point, ["clustered_markers_layer", "unique_markers_layer"], null);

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

      SearchPageGlobals.setChosenBusinessLocation(selectedMiniBusinessLocation);
      focusedOnMarker = true;
      await _updateBusinessIconPotisions();
      // await sheetController.animateTo(0.45,
      //     duration: Duration(milliseconds: 200), curve: Curves.easeOut);

      // await innerSheetController.animateTo(
      //     ((SearchPageGlobals.businessThumbnailOffsets[
      //             selectedMiniBusinessLocation.locationId]) ??
      //         0),
      //     duration: const Duration(milliseconds: 200),
      //     curve: Curves.easeOut);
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

        // 2. Offset the attribution button from that corner (x, y in logical pixels)
        attributionButtonMargins: const Point(16, 100),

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
                  : map_gl.LatLng(
                      UserService.userLocation[0], UserService.userLocation[1]),
          tilt: 0,
          zoom: 16,
        ),
        trackCameraPosition: true,
        compassEnabled: false,
        compassViewPosition: map_gl.CompassViewPosition.topRight,
        // Uses a Point(x, y) for margins instead of EdgeInsets
        compassViewMargins: const Point(16.0, 100.0),

        scrollGesturesEnabled: !_lockCamera,
        zoomGesturesEnabled: !_lockCamera,
        rotateGesturesEnabled: !_lockCamera,
        tiltGesturesEnabled: !_lockCamera,
        onCameraMoveStarted: (reason) async {
          if (reason == map_gl.CameraMoveReason.gesture) {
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
        onMapClick: (_, map_gl.LatLng latLng) {
          if (SearchPageGlobals.mapMode.value == MainSearchPageMode.choosing) {
            final tappedLat = latLng.latitude;
            final tappedLng = latLng.longitude;
            UserService.userLocation = [tappedLat, tappedLng];
            UserService.userLocation = UserService.userLocation;
            SearchPageGlobals.changeMapLocation(UserService.userLocation);
            SearchPageGlobals.reloadUserPosition();
            SearchPageGlobals.mapMode.value = MainSearchPageMode.map;
          } else {
            _lockCamera = false;
            SearchPageGlobals.mapMode.value = MainSearchPageMode.map;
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

                    foregroundColor:
                        AppColors.text, // Sets the color of the icon itself
                  ),
                  onPressed: () {
                    if (cameraIsAtUserLocation.value) {
                      if (userIconZoomedIn) {
                        userIconZoomedIn = false;
                        SearchPageGlobals.changeMapLocation(
                            UserService.userLocation,
                            duration: Duration(seconds: 1),
                            zoom: 13);
                      } else {
                        userIconZoomedIn = true;
                        SearchPageGlobals.changeMapLocation(
                            UserService.userLocation,
                            duration: Duration(seconds: 1),
                            zoom: 15);
                      }
                    } else {
                      userIconZoomedIn = false;
                      cameraIsAtUserLocation.value = true;
                      SearchPageGlobals.changeMapLocation(
                          UserService.userLocation,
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
                IconData icon = Icons.location_searching_rounded;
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
                        onTap: () {
                          SearchPageGlobals.reloadMap();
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
              return SizedBox();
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
      ValueListenableBuilder<bool>(
        valueListenable: SearchPageGlobals.isLoading,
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
    this.alt = false,
  });

  final int businessType;
  final bool verified;
  final bool alt;

  @override
  Widget build(BuildContext context) {
    String iconPath = (alt
            ? businessIconLookupAlt[businessType]
            : businessIconLookup[businessType]) ??
        "assets/icons/svg_logo.png";

    Widget veriBadge = verified
        ? const SizedBox.shrink()
        : Image.asset("assets/icons/business_icons/unverified_badge_mini.png",
            width: 15, height: 15);

    final Widget businessMarkerMain = SizedBox(
        width: 58,
        height: 44,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: AlignmentGeometry.center,
          children: [
            Positioned(
                left: 0,
                bottom: 0,
                child: Image.asset(
                  iconPath,
                  width: 32,
                  height: 32,
                  cacheWidth: 64,
                  cacheHeight: 64,
                )),
            Positioned(left: 32 - 8, bottom: 0, child: veriBadge),
          ],
        ));

    return businessMarkerMain;
  }
}
