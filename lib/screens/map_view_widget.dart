import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as map_gl;
import 'package:nextfind/helpers/debug_options.dart';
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

  late final DraggableScrollableController sheetController;

  late ScrollController innerSheetController;

  late Map<String, double> businessThumbnailOffsets;

  late double? cachedBusinessWidgetHeight;

  late bool userIconZoomedIn;

  late bool mapReady;

  late final Map<String, GlobalKey> thumbnailKeys;

  double? fullScreenHeight;

  @override
  void initState() {
    cachedBusinessWidgetHeight = null;
    initComplete = false;
    mapReady = false;
    sourceAddedAlready = false;
    userSourceAdded = false;
    userIconZoomedIn = false;
    _lockCamera = false;
    cameraIsAtUserLocation = ValueNotifier(false);
    sheetController = DraggableScrollableController();
    innerSheetController = ScrollController();
    thumbnailKeys = {};
    businessThumbnailOffsets = {};

    super.initState();

    mapReady = false;

    SearchPageGlobals.runSearchTrigger.addListener(() async {
      if (!mapReady) return;
      await SearchPageGlobals.runSearchApiCall();
      SearchPageGlobals.reloadUserPosition();
      await _updateBusinessIconPotisions();
    });

    SearchPageGlobals.reloadUserPositionTrigger.addListener(() async {
      if (!mapReady) return;
      await _updateUserPointPosition(UserService.userLocation);
    });

    initComplete = true;
    SearchPageGlobals.isLoading.value = false;
  }

  GlobalKey _keyFor(String locationId) {
    return thumbnailKeys.putIfAbsent(
      locationId,
      () => GlobalKey(debugLabel: locationId),
    );
  }

  Future<void> _scrollToTarget(GlobalKey? targetKey) async {
    if (targetKey == null) return;
    final targetContext = targetKey.currentContext;
    if (targetContext == null) return;

    if (sheetController.isAttached) {
      await sheetController.animateTo(
        0.45,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final renderObject = targetContext.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.hasSize) return;

      await Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        alignment: 0.0,
      );
    });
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
              color:
                  AppColors.primary, // The background/fill color of the circle
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white, // The color of the outline
                width: 1.5, // The thickness of the outline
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

  ///* Register an Icon with a string using location_id
  Future<void> addIconMiniBusinessToMap(
      MiniBusinessLocation miniBusinessLocation, int index) async {
    try {
      if (!mounted ||
          SearchPageGlobals.mapMode.value == MainSearchPageMode.list ||
          !mapReady) {
        SearchPageGlobals.businessMarkerIconCache.clear();
        return;
      }

      final int businessIconCacheKey = miniBusinessLocation.type;

      if (SearchPageGlobals.businessMarkerIconCache
              .containsKey(businessIconCacheKey) &&
          NextfindDebugOptions.cacheBusinessMarkerIcons) {
        final widgetList =
            SearchPageGlobals.businessMarkerIconCache[businessIconCacheKey]!;
        await SearchPageGlobals.mapController
            ?.addImage("BUSINESSMARKERICON_INDEX:$index", widgetList);
      } else {
        final Uint8List? businessMarker = (await loadAndRegisterWidgetIcon(
            context,
            BusinessMarker(
                miniBusinessLocation: miniBusinessLocation, index: index),
            "BUSINESSMARKERICON_INDEX:$index"));

        if (!mounted ||
            SearchPageGlobals.mapMode.value == MainSearchPageMode.list ||
            !mapReady ||
            businessMarker == null) {
          SearchPageGlobals.businessMarkerIconCache.clear();
          return;
        }
        SearchPageGlobals.businessMarkerIconCache[businessIconCacheKey] =
            businessMarker;
      }
    } finally {}
  }

  ///* This function removes all the previous icons and adds new ones.
  Future<void> _updateBusinessIconPotisions() async {
    if (!mapReady || SearchPageGlobals.isLoading.value) return;

    SearchPageGlobals.isLoading.value = true;

    await SearchPageGlobals.mapController?.clearSymbols();
    int index = 0;

    List<Map> features = [];
    final miniBusinessLocations = SearchPageGlobals.miniBusinessLocations.value;

    for (MiniBusinessLocation miniBusinessLocation in miniBusinessLocations) {
      await addIconMiniBusinessToMap(miniBusinessLocation, index);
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
          "iconId": "BUSINESSMARKERICON_INDEX:$index",
          "rating": miniBusinessLocation.averageRating!.toStringAsFixed(1),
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
      SearchPageGlobals.isLoading.value = false;
    } else {
      await loadAndRegisterWidgetIcon(
          context,
          Container(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20), color: AppColors.text),
            width: 10,
            height: 10,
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
            ['get', 'index'],
            ")",
          ],
          textJustify: 'left',
          textSize: 12,
          textAnchor: 'left',
          textOffset: [1.2, 0.5],
          textFont: ['Open Sans Bold', 'Arial Unicode MS Regular'],
          textColor: AppColors.text.toHexStringRGB(),
          iconImage: [
            'get',
            'iconId'
          ], // 3. Tells it to read the 'id' property from your GeoJSON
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
      await sheetController.animateTo(0.45,
          duration: Duration(milliseconds: 200), curve: Curves.easeOut);

      await innerSheetController.animateTo(
          ((businessThumbnailOffsets[
                      selectedMiniBusinessLocation.locationId]) ??
                  0) -
              50,
          duration: Duration(milliseconds: 200),
          curve: Curves.easeOut);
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
          tilt: 60,
          zoom: 16,
        ),
        trackCameraPosition: true,
        compassEnabled: true,
        compassViewPosition: map_gl.CompassViewPosition.topRight,
        // Uses a Point(x, y) for margins instead of EdgeInsets
        compassViewMargins: Point(16.0, 100.0),

        scrollGesturesEnabled: !_lockCamera,
        zoomGesturesEnabled: !_lockCamera,
        rotateGesturesEnabled: !_lockCamera,
        tiltGesturesEnabled: !_lockCamera,
        onCameraMoveStarted: (reason) async {
          reason;
          if (reason == map_gl.CameraMoveReason.gesture) {
            cameraIsAtUserLocation.value = false;
            userIconZoomedIn = false;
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
          bottom: 80,
          right: 10,
          child: ValueListenableBuilder(
              valueListenable: cameraIsAtUserLocation,
              builder: (_, __, ___) {
                IconData icon = Icons.location_searching_rounded;
                if (cameraIsAtUserLocation.value) {
                  icon = Icons.my_location_rounded;
                }
                return IconButton(
                  icon: Icon(icon, size: 35),
                  color: AppColors.text,
                  highlightColor: AppColors.leveled,
                  splashColor: AppColors.leveled,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: EdgeInsets.all(10),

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
                            zoom: 11);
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
      DraggableScrollableSheet(
        initialChildSize: exactFraction, // Starts taking up 30% of the screen
        minChildSize: exactFraction,
        maxChildSize: 1, // Expands up to 80%
        snap: true,
        controller: sheetController,
        snapSizes: [exactFraction, 0.45, 1],
        shouldCloseOnMinExtent: false,
        builder: (BuildContext context, ScrollController scrollController) {
          innerSheetController = scrollController;
          GlobalKey? usedKey;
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
                              final double eased =
                                  Curves.easeInOut.transform(fadeValue);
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
                                                "Tap to Open Up List View",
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

                if (cachedBusinessWidgetHeight == null &&
                    locations.isNotEmpty) {
                  LayoutBuilder(builder: (context, size) {
                    if (size != Size.zero &&
                        cachedBusinessWidgetHeight != size.height) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          setState(() {
                            cachedBusinessWidgetHeight = size.height;
                          });
                        }
                      });
                    }
                    double offsetCounter = 55;
                    for (MiniBusinessLocation location in locations) {
                      offsetCounter += cachedBusinessWidgetHeight ?? 200 + 40;
                      businessThumbnailOffsets[location.locationId] =
                          offsetCounter;
                    }
                    return BusinessLocationMiniThumbnail(
                        locationId: locations[0].locationId);
                  });
                } else {
                  log.i("YYYYYYYYYY");
                }

                return container;
              });
        },
      ),
      Positioned(
        top: 0,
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
        ]),
      ),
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
            final double eased = Curves.easeInOut.transform(fadeValue);
            return Positioned(
              bottom: eased * 50,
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
                                  child: MyText("To Map")))))),
            );
          }),
      ValueListenableBuilder<bool>(
        valueListenable: SearchPageGlobals.isLoading,
        builder: (_, choosing, __) {
          if ([MainSearchPageMode.thumbnail, MainSearchPageMode.list]
                  .contains(SearchPageGlobals.mapMode.value) ||
              !choosing) {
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
    required this.miniBusinessLocation,
    required this.index,
  });

  final MiniBusinessLocation miniBusinessLocation;
  final int index;

  @override
  Widget build(BuildContext context) {
    String iconPath = businessIconLookupAlt[miniBusinessLocation.type] ??
        "assets/icons/svg_logo.png";
    bool verified = miniBusinessLocation.verified;
    String ratingtext = "-";

    if (miniBusinessLocation.averageRating != null) {
      ratingtext = miniBusinessLocation.averageRating!.toStringAsFixed(1);
    }
    ratingtext = "";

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
            // Positioned(
            //   left: 15,
            //   top: 0,
            //   child: Container(
            //     padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            //     decoration: BoxDecoration(
            //       borderRadius: BorderRadius.circular(10),
            //       color: AppColors.leveled,
            //     ),
            //     child: MyText(
            //       ratingtext,
            //       size: 12,
            //       color: AppColors.text,
            //     ),
            //   ),
            // ),
            Positioned(left: 32 - 8, bottom: 0, child: veriBadge),
          ],
        ));

    // Tier 1: Distance Dot
    return businessMarkerMain;
  }

  //       if (businessMrkerLevel == BusinessMarkerLevel.full) ...[
  //         const SizedBox(width: 8),
  //         // Text Details
  //         Column(
  //           crossAxisAlignment: CrossAxisAlignment.start,
  //           mainAxisSize: MainAxisSize.min,
  //           children: [
  //             SizedBox(
  //               width: 100,
  //               child: MyText(
  //                 miniBusinessLocation.name,
  //                 size: 12,
  //                 overflow: TextOverflow.ellipsis,
  //                 maxlines: 1,
  //               ),
  //             ),
  //             SizedBox(
  //               width: 100,
  //               child: MyText(
  //                 businessTypeLookup[miniBusinessLocation.type] ?? '',
  //                 size: 10,
  //                 overflow: TextOverflow.ellipsis,
  //                 maxlines: 1,
  //               ),
  //             ),
  //           ],
  //         ),
  //       ],
  //     ],
  //   ),
  // );
}
