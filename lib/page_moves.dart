import 'package:material_ui/material_ui.dart';
import 'package:nextfind/services/user_services.dart';
import 'package:nextfind/widgets/main_widgets.dart';
import 'package:nextfind/screens/homepage.dart';
import 'package:nextfind/screens/searchpage.dart';
import 'package:nextfind/services/search_services.dart';
import 'package:nextfind/screens/map_view_widget.dart';
import 'package:nextfind/screens/userpage.dart';
import 'package:nextfind/screens/businesspage.dart';
import 'package:nextfind/screens/favorite_locations_page.dart';
import 'package:flutter/services.dart';

import 'package:go_router/go_router.dart';

void showErrorMessage(BuildContext context, dynamic message) {
  showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: AppColors.background,
          constraints: const BoxConstraints(
              minHeight: 100, minWidth: 200, maxHeight: 300),
          child: Center(
              child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: SizedBox(
                      // width: 200,
                      child: MyText(
                          textAlign: TextAlign.center,
                          message.toString(),
                          size: 25)))),
        );
      });
}

void goToSearchPage(BuildContext context) {
  if (SearchServices.locationTextController.text == "Current Location") {
    SearchServices.setLocationToPhysicalLocation().then((result) {});
  }
  context.go("/search/map");
  SearchPageGlobals.reloadMap();
}

// Global route observer to track page visibility
final RouteObserver<ModalRoute<void>> routeObserver =
    RouteObserver<ModalRoute<void>>();

final GoRouter router = GoRouter(initialLocation: "/home", observers: [
  routeObserver
], routes: [
  StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        // return ScaffoldWithNavBar(navigationShell: navigationShell);
        return AnnotatedRegion<SystemUiOverlayStyle>(
            value: const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
            ),
            child: Scaffold(
                body: navigationShell,
                bottomNavigationBar: NavigationBar(
                    indicatorShape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                          12.0), // Adjust corner roundness here
                    ),
                    backgroundColor: AppColors.background,
                    height: 50.0,
                    indicatorColor: AppColors.background,
                    overlayColor: WidgetStateProperty.resolveWith((states) {
                      // Color and style when the tab is NOT selected
                      return const Color.fromARGB(81, 163, 222, 0);
                    }),
                    labelTextStyle: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.selected)) {
                        // Color and style when the tab IS selected
                        return const TextStyle(
                          color: AppColors.text,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          height: 0.1,
                        );
                      }
                      // Color and style when the tab is NOT selected
                      return const TextStyle(
                        color: AppColors.deselected,
                        fontSize: 12,
                        height: 0.1,
                      );
                    }),
                    selectedIndex: navigationShell.currentIndex,
                    labelPadding: const EdgeInsets.only(bottom: 10),
                    onDestinationSelected: (index) {
                      navigationShell.goBranch(
                        index,
                        initialLocation: index == navigationShell.currentIndex,
                      );

                      if (index == 1) {
                        SearchPageGlobals.reloadMap();
                      }
                    },
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(
                          Icons.home_outlined,
                          color: AppColors.deselected,
                        ),
                        selectedIcon: Icon(
                          Icons.home,
                          color: AppColors.text,
                        ),
                        label: 'Home',
                        tooltip: "homepage",
                      ),
                      NavigationDestination(
                        icon: Icon(
                          Icons.search,
                          color: AppColors.deselected,
                        ),
                        selectedIcon: Icon(
                          Icons.search,
                          color: AppColors.text,
                        ),
                        label: 'Search',
                        tooltip: "Search for businesses",
                      ),
                      NavigationDestination(
                        icon: Icon(
                          Icons.person_outline,
                          color: AppColors.deselected,
                        ),
                        selectedIcon: Icon(
                          Icons.person,
                          color: AppColors.text,
                        ),
                        label: 'Profile',
                        tooltip: "view Profile and Settings",
                      ),
                    ])));
      },
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(
            path: "/home",
            builder: (context, state) => const HomePage(),
          )
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: "/search/map",
            builder: (context, state) => const MapSearchView(),
            onExit: (context, state) {
              // SearchPageGlobals.mapReady = false;
              return true;
            },
          )
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: "/profile",
            builder: (context, state) => const UserPage(),
          )
        ]),
      ]),
  GoRoute(
    path: "/search/initial/:tag",
    pageBuilder: (context, state) => CustomTransitionPage(
      key: state.pageKey,
      child: Material(
        color: Colors.transparent,
        child: FullScreenSearchWidget(
            tag: state.pathParameters["tag"]!,
            startOn: state.uri.queryParameters["startOn"]),
      ),
      opaque: false,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        var slideAnimation = Tween<Offset>(
          begin: const Offset(0.0, 0.05),
          end: Offset.zero,
        ).animate(CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        ));
        return SlideTransition(
          position: slideAnimation,
          child: FadeTransition(
            opacity: animation,
            child: child,
          ),
        );
      },
    ),
  ),
  GoRoute(
    path: "/business-location/:id",
    // builder: (context, state) => SearchPageGlobals.mapReady = false,
    pageBuilder: (context, state) => CustomTransitionPage(
      transitionDuration: Duration(milliseconds: 300),
      key: state.pageKey,
      child: Material(
        color: Colors.transparent,
        child:
            BusinessLocationFullPage(locationId: state.pathParameters["id"]!),
      ),
      opaque: false,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        var slideAnimation = Tween<Offset>(
          begin: const Offset(0.0, 1), // Starts just slightly lower (5% down)
          end: Offset.zero,
        ).animate(CurvedAnimation(
            parent: animation,
            curve: Curves.easeOut,
            reverseCurve: Curves.easeIn));

        return RepaintBoundary(
            child: SlideTransition(
          position: slideAnimation,
          child: child,
        ));
      },
    ),
  )
]);
