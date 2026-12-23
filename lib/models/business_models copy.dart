// import 'package:latlong2/latlong.dart';
// import 'package:nextfind/services/user_services.dart';
// import 'package:nextfind/services/search_services.dart';
// import 'package:nextfind/helpers/conversions.dart';
// import 'dart:math';
// import 'package:intl/intl.dart';

// bool isBetween(DateTime start, DateTime end, DateTime now) {
//   return now.isAfter(start) && now.isBefore(end);
// }

// DateTime combineDateAndTime(DateTime date, String timeString,
//     {String pattern = 'HH:mm'}) {
//   final parsedTime = DateFormat(pattern).parse(timeString);

//   return DateTime(
//     date.year,
//     date.month,
//     date.day,
//     parsedTime.hour,
//     parsedTime.minute,
//     parsedTime.second,
//   );
// }

// class BusinessLocation {
//   BusinessLocation({
//     required this.locationId,
//     required this.location,
//     required this.businessId,
//     required this.name,
//     required this.type,
//     required this.address,
//     required this.verified,
//     required this.buildingNumber,
//     this.openHours,
//     this.averageRating,
//     this.thumbnailPath,
//     this.numRatings,
//     this.over18 = false,
//     this.website,
//     this.links,
//     this.description,
//     this.phoneNumber,
//     required this.tags,
//     this.timeZone = "Europe/London",
//     this.imagePaths = const [],
//   });

//   final String locationId;
//   final String businessId;
//   final String name;
//   final int type;
//   final List location;
//   final Map address;
//   final bool verified;
//   final Map? openHours;
//   final num? averageRating;
//   final int? numRatings;
//   final String? thumbnailPath;
//   final bool over18;
//   final String? website;
//   final Map? links;
//   final String? description;
//   final String? phoneNumber;
//   final String timeZone;
//   final int buildingNumber;
//   final List<int> tags;

//   List<String> imagePaths;

//   double? getDistanceFromUser() {
//     if (UserService.userLocation.value == null) {
//       return null;
//     }

//     const distance = Distance();

//     return distance(
//             LatLng(UserService.userLocation.value![0],
//                 UserService.userLocation.value![1]),
//             LatLng(location[0], location[1])) *
//         (SearchServices.isMetric.value ? 1 : 1 / 1.60934);
//   }

//   String getFormattedDistanceFromUser() {
//     final distance = getDistanceFromUser();

//     if (distance == null) {
//       return "-";
//     }

//     final double km = distance / 1000;

//     final double miles = kmToMiles(km);

//     return "${(SearchServices.isMetric.value ? km : miles).toStringAsPrecision(2)} ${SearchServices.isMetric.value ? "km" : "mi"}";
//   }

//   factory BusinessLocation.fromJson(Map<String, dynamic> json) {
//     return BusinessLocation(
//         locationId: json["business_location_id"],
//         businessId: json["business_id"],
//         name: json["business_name"],
//         type: json["primary_type"],
//         tags: List<int>.from(json["tags"]),
//         buildingNumber: json["building_number"],
//         location: json["location"],
//         address: json["address"],
//         verified: json["verified"],
//         openHours: json["open_hours"],
//         averageRating: json["rating_average"],
//         over18: json["over_18"],
//         numRatings: json["rating_count"],
//         description: json["business_description"] ?? "",
//         website: json["website"],
//         links: json["links"],
//         timeZone: json["timezone"] ?? "Europe/London",
//         phoneNumber: json["phone_number"]);
//   }
// }

// class MiniBusinessLocation {
//   const MiniBusinessLocation(
//       {required this.locationId,
//       required this.businessId,
//       required this.name,
//       required this.type,
//       required this.location,
//       required this.address,
//       required this.verified,
//       this.openHours,
//       this.averageRating,
//       this.thumbnailPath,
//       this.numRatings,
//       this.over18 = false,
//       required this.buildingNumber,
//       required this.tags});

//   final String locationId;
//   final String businessId;
//   final String name;
//   final int type;
//   final List<double> location;
//   final Map address;
//   final bool verified;
//   final Map? openHours;
//   final num? averageRating;
//   final int? numRatings;
//   final String? thumbnailPath;
//   final bool over18;
//   final int buildingNumber;
//   final List<int> tags;

//   @override
//   bool operator ==(Object other) {
//     // 1. Check if they are the exact same instance in memory
//     if (identical(this, other)) return true;

//     // 2. Check if 'other' is of the same type
//     return other is MiniBusinessLocation &&
//         // 3. Compare all the fields you care about
//         other.locationId == locationId &&
//         other.businessId == businessId &&
//         other.name == name &&
//         other.type == type &&
//         other.location == location &&
//         other.address == address &&
//         other.verified == verified &&
//         other.openHours == openHours &&
//         other.averageRating == averageRating &&
//         other.over18 == over18 &&
//         other.numRatings == numRatings &&
//         other.thumbnailPath == thumbnailPath &&
//         other.buildingNumber == buildingNumber &&
//         other.tags == tags;
//   }

//   @override
//   int get hashCode => Object.hash(
//       locationId,
//       businessId,
//       name,
//       type,
//       location,
//       address,
//       verified,
//       openHours,
//       averageRating,
//       over18,
//       numRatings,
//       thumbnailPath,
//       buildingNumber,
//       tags);

//   ({DateTime openTime, DateTime closeTime})? getTimesForDateTime(
//       DateTime dateTime) {
//     final openTimes = openHours;

//     if (openTimes != null) {
//       final weekday = DateTime.now().weekday.toString();

//       if (openTimes.containsKey(weekday)) {
//         List<dynamic> times = openTimes[weekday];
//         final now = DateTime.now();

//         DateTime openTime = combineDateAndTime(now, times[0]);

//         DateTime closeTime = combineDateAndTime(now, times[1]);
//         return (openTime: openTime, closeTime: closeTime);
//       }
//     }
//     return null;
//   }

//   ({String parsed, bool open, DateTime signTime, String indepthParsed})?
//       parseOpeningAndClosingTimes() {
//     bool open = false;

//     String? openString;

//     final openTimes = openHours;

//     Duration? timeUntil;

//     String? indepthParsed;

//     if (openTimes != null) {
//       final weekday = DateTime.now().weekday.toString();

//       if (openTimes.containsKey(weekday)) {
//         List<dynamic> times = openTimes[weekday];
//         final now = DateTime.now();

//         DateTime openTime = combineDateAndTime(now, times[0]);

//         DateTime closeTime = combineDateAndTime(now, times[1]);

//         if (openTime.isAfter(closeTime)) {
//           closeTime = closeTime.add(const Duration(days: 1));
//           incrementedDate = true;
//         }

//         if (isBetween(openTime, closeTime, now) == true) {
//           open = true;

//           signTime = times[1];
//           significantTime = closeTime;

//           timeUntil = closeTime.difference(now);
//         } else {
//           signTime = times[0];

//           if (now.isAfter(closeTime)) {
//             openTime = openTime.add(const Duration(days: 1));
//             incrementedDate = true;
//           }
//           significantTime = openTime;

//           timeUntil = openTime.difference(now);
//         }
//       }

//       if (signTime != null) {
//         if (open) {
//           if (timeUntil!.inMinutes < 45) {
//             openString = "Open - Closes in ${timeUntil.inMinutes} mintues";
//             indepthParsed =
//                 "This business will close at $signTime${incrementedDate ? " tommorow" : ""} (${timeUntil.inMinutes} minutes)";
//           } else if (timeUntil.inHours < 2) {
//             openString =
//                 "Open - Closes at $signTime${incrementedDate ? " tommorow" : ""}";
//             indepthParsed =
//                 "This business will close at $signTime${incrementedDate ? " tommorow" : ""}";
//           }
//         } else {
//           openString =
//               "Closed - Opens at $signTime${incrementedDate ? " tommorow" : ""}";
//           indepthParsed =
//               "This business is closed and will open at $signTime${incrementedDate ? " tommorow" : ""} ";
//         }
//       }
//     }
//     if (openString == null) {
//       return null;
//     }
//     return (
//       parsed: openString,
//       open: open,
//       signTime: significantTime!,
//       indepthParsed: indepthParsed!
//     );
//   }

//   /// Returns the distance from this business to the user in <b>meters</b>
//   double? getDistanceFromUser() {
//     if (UserService.userLocation.value == null) {
//       return null;
//     }

//     const distance = Distance();

//     return distance(
//             LatLng(UserService.userLocation.value![0],
//                 UserService.userLocation.value![1]),
//             LatLng(location[0], location[1])) *
//         (SearchServices.isMetric.value ? 1 : 1 / 1.60934);
//   }

//   /// Returns the distance from this business formatted in either miles or kilometers
//   String getFormattedDistanceFromUser() {
//     final distance = getDistanceFromUser();

//     if (distance == null) {
//       return "-";
//     }

//     final double km = distance / 1000;

//     final double miles = kmToMiles(km);

//     return "${(SearchServices.isMetric.value ? km : miles).toStringAsPrecision(2)} ${SearchServices.isMetric.value ? "km" : "mi"}";
//   }

//   factory MiniBusinessLocation.fromJson(Map<String, dynamic> json) {
//     List<double> location = [...SearchPageGlobals.searchingLocation];
//     final random = Random();
//     location[0] +=
//         (random.nextDouble() - 0.5) * 2 * SearchPageGlobals.searchRadius / 10;
//     location[1] +=
//         (random.nextDouble() - 0.5) * 2 * SearchPageGlobals.searchRadius / 10;

//     Map openingtimes = {
//       // "1": ["09:30", "22:30"],
//       // "2": ["09:30", "22:30"],
//       // "3": ["09:30", "22:30"],
//       // "4": ["09:30", "22:30"],
//       // "5": ["09:30", "22:30"],
//       // "6": ["09:30", "22:30"],
//       // "7": ["09:30", "22:30"]
//     };

//     for (String i in ["1", "2", "3", "4", "5", "6", "7"]) {
//       final now = DateTime.now();
//       final openTime =
//           now.add(Duration(minutes: -1 * (random.nextInt(40) + 10)));
//       final closingTime = openTime.add(Duration(minutes: random.nextInt(120)));

//       openingtimes[i] = [
//         DateFormat('HH:mm').format(closingTime),
//         DateFormat('HH:mm').format(openTime),
//       ];
//     }

//     return MiniBusinessLocation(
//       locationId: json["business_location_id"],
//       businessId: json["business_id"],
//       name: json["business_name"],
//       type: json["primary_type"],
//       location: location,
//       tags: List<int>.from(json["tags"]),
//       address: json["address"],
//       verified: json["verified"],
//       openHours: openingtimes,
//       averageRating: json["rating_average"],
//       over18: json["over_18"],
//       numRatings: json["rating_count"],
//       thumbnailPath: json["thumbnail_path"],
//       buildingNumber: json["building_number"],
//     );
//   }
// }

// class Business {
//   const Business({
//     required this.id,
//     required this.name,
//     required this.macroType,
//     required this.locations,
//     required this.primaryType,
//     required this.owneremail,
//     this.createdAt,
//     this.website,
//     this.links = const {},
//     this.email,
//     this.meanRating,
//     this.services = const [],
//     this.desc,
//     this.secondaryTypes = const [],
//     this.gasSafe = false,
//     this.elecSafe = false,
//     this.badges = const [],
//     this.openToday = false,
//     this.openHours,
//     this.openDays,
//     this.ratings = const [],
//   });

//   final String name;
//   final String? createdAt;
//   final String? website;
//   final Map? links;
//   final String? email;
//   final double? meanRating;
//   final List services;
//   final String? desc;
//   final String macroType;
//   final List secondaryTypes;
//   final bool gasSafe;
//   final bool elecSafe;
//   final List locations;
//   final int primaryType;
//   final List badges;
//   final int id;
//   final bool? openToday;
//   final dynamic openHours;
//   final dynamic openDays;
//   final String owneremail;
//   final List ratings;
// }
