import 'package:latlong2/latlong.dart';
import 'package:nextfind/services/user_services.dart';
import 'package:nextfind/services/search_services.dart';
import 'package:nextfind/helpers/conversions.dart';
import 'dart:math';
import 'package:intl/intl.dart';

/// To check if a time is between <b>start</b> and <b>end</b>
bool isBetween(DateTime start, DateTime end, DateTime now) {
  return now.isAfter(start) && now.isBefore(end);
}

DateTime combineDateAndTime(DateTime date, String timeString,
    {String pattern = 'HH:mm'}) {
  final parsedTime = DateFormat(pattern).parse(timeString);

  return DateTime(
    date.year,
    date.month,
    date.day,
    parsedTime.hour,
    parsedTime.minute,
    parsedTime.second,
  );
}

class BusinessLocation {
  BusinessLocation({
    required this.locationId,
    required this.location,
    required this.businessId,
    required this.name,
    required this.type,
    required this.address,
    required this.verified,
    required this.buildingNumber,
    this.openHours,
    this.averageRating,
    this.thumbnailPath,
    this.numRatings,
    this.over18 = false,
    this.website,
    this.links,
    this.description,
    this.phoneNumber,
    required this.tags,
    this.timeZone = "Europe/London",
    this.imagePaths = const [],
  });

  final String locationId;
  final String businessId;
  final String name;
  final int type;
  final List location;
  final Map address;
  final bool verified;
  final Map? openHours;
  final num? averageRating;
  final int? numRatings;
  final String? thumbnailPath;
  final bool over18;
  final String? website;
  final Map? links;
  final String? description;
  final String? phoneNumber;
  final String timeZone;
  final int buildingNumber;
  final List<int> tags;

  List<String> imagePaths;

  double? getDistanceFromUser() {
    if (UserService.userLocation.value == null) {
      return null;
    }

    const distance = Distance();

    return distance(
            LatLng(UserService.userLocation.value![0],
                UserService.userLocation.value![1]),
            LatLng(location[0], location[1])) *
        (SearchServices.isMetric.value ? 1 : 1 / 1.60934);
  }

  String getFormattedDistanceFromUser() {
    final distance = getDistanceFromUser();

    if (distance == null) {
      return "-";
    }

    final double km = distance / 1000;

    final double miles = kmToMiles(km);

    return "${(SearchServices.isMetric.value ? km : miles).toStringAsPrecision(2)} ${SearchServices.isMetric.value ? "km" : "mi"}";
  }

  factory BusinessLocation.fromJson(Map<String, dynamic> json) {
    return BusinessLocation(
        locationId: json["business_location_id"],
        businessId: json["business_id"],
        name: json["business_name"],
        type: json["primary_type"],
        tags: List<int>.from(json["tags"]),
        buildingNumber: json["building_number"],
        location: json["location"],
        address: json["address"],
        verified: json["verified"],
        openHours: json["open_hours"],
        averageRating: json["rating_average"],
        over18: json["over_18"],
        numRatings: json["rating_count"],
        description: json["business_description"] ?? "",
        website: json["website"],
        links: json["links"],
        timeZone: json["timezone"] ?? "Europe/London",
        phoneNumber: json["phone_number"]);
  }
}

class MiniBusinessLocation {
  const MiniBusinessLocation(
      {required this.locationId,
      required this.businessId,
      required this.name,
      required this.type,
      required this.location,
      required this.address,
      required this.verified,
      this.openHours,
      this.averageRating,
      this.thumbnailPath,
      this.numRatings,
      this.over18 = false,
      required this.buildingNumber,
      required this.tags});

  final String locationId;
  final String businessId;
  final String name;
  final int type;
  final List<double> location;
  final Map address;
  final bool verified;
  final Map? openHours;
  final num? averageRating;
  final int? numRatings;
  final String? thumbnailPath;
  final bool over18;
  final int buildingNumber;
  final List<int> tags;

  @override
  bool operator ==(Object other) {
    // 1. Check if they are the exact same instance in memory
    if (identical(this, other)) return true;

    // 2. Check if 'other' is of the same type
    return other is MiniBusinessLocation &&
        // 3. Compare all the fields you care about
        other.locationId == locationId &&
        other.businessId == businessId &&
        other.name == name &&
        other.type == type &&
        other.location == location &&
        other.address == address &&
        other.verified == verified &&
        other.openHours == openHours &&
        other.averageRating == averageRating &&
        other.over18 == over18 &&
        other.numRatings == numRatings &&
        other.thumbnailPath == thumbnailPath &&
        other.buildingNumber == buildingNumber &&
        other.tags == tags;
  }

  @override
  int get hashCode => Object.hash(
      locationId,
      businessId,
      name,
      type,
      location,
      address,
      verified,
      openHours,
      averageRating,
      over18,
      numRatings,
      thumbnailPath,
      buildingNumber,
      tags);

  ({DateTime openTime, DateTime closeTime})? getTimesForDateTime(
      DateTime dateTime) {
    final openTimes = openHours;

    if (openTimes != null) {
      final weekday = DateTime.now().weekday.toString();

      if (openTimes.containsKey(weekday)) {
        List<dynamic> times = openTimes[weekday];
        final now = DateTime.now();

        DateTime openTime = combineDateAndTime(now, times[0]);

        DateTime closeTime = combineDateAndTime(now, times[1]);
        return (openTime: openTime, closeTime: closeTime);
      }
    }
    return null;
  }

  ({String parsed, bool open, DateTime? signTime, String indepthParsed})?
      parseOpeningAndClosingTimes() {
    bool open = false;
    DateTime? importantTime;

    final now = DateTime.now();
    final tommorow = now.add(const Duration(days: 1));

    final todayTimes = getTimesForDateTime(now);
    final tommorowTimes = getTimesForDateTime(tommorow);

    if (todayTimes != null) {
      final openTime = todayTimes.openTime;
      final closeTime = todayTimes.closeTime;
      String? parsedText;
      String? inDepthParsedText;
      bool todayInverse = false;
      DateTime latestTime;

      if (openTime.isAfter(closeTime)) {
        //* Inverse Logic ( close < open )
        todayInverse = true;
        latestTime = openTime;

        if (isBetween(closeTime, openTime, now)) {
          //*If the time x is between ClOSE and OPEN , then the busines is CLOSED ([---CLOSED---now---OPEN---])
          open = false;
          importantTime = openTime;
        } else {
          //*If the time x NOT is between ClOSE and OPEN , then the busines is OPEN ([--CLOSED---OPEN----now] <- OR -> [now----CLOSED---OPEN--])
          open = true;
          if (now.isBefore(closeTime)) {
            importantTime = closeTime;
          }
        }
      } else {
        //* Normal Logic
        todayInverse = false;
        latestTime = closeTime;

        if (isBetween(openTime, closeTime, now)) {
          //*If the time x is between OPEN and CLOSED , then the busines is OPEN ([---OPEN---now---CLOSED---])
          open = false;
          importantTime = closeTime;
        } else {
          //*If the time x NOT is between OPEN and CLOSED , then the busines is OPEN ([--OPEN---CLOSED----now] <- OR -> [now----OPEN---CLOSED--])
          open = true;
          if (now.isBefore(openTime)) {
            importantTime = openTime;
          }
        }
      }

      //*Tommorow's opening time could be inverse or not
      //*Only need to get tommorows if we are past the latest time
      //* ([OPEN----CLOSED---now]) or ([CLOSED----OPEN---now])
      if (now.isAfter(latestTime)) {
        if (tommorowTimes != null) {
          final tommorowOpenTime = tommorowTimes.openTime;
          final tommorowCloseTime = tommorowTimes.closeTime;

          //* ----TOMMOROW INVERSE----
          //* ([--CLOSED----OPEN---] -> [---CLOSED---OPEN--])
          if (tommorowOpenTime.isAfter(tommorowCloseTime)) {
            if (todayInverse) {
              //* In this case , the important time is tommorows closing time
              //* ([--CLOSED----OPEN---now] -> [---[CLOSED]---OPEN--])
              importantTime = tommorowCloseTime;
            } else if (!todayInverse) {
              //* In this case , the important time is tommorows opening time
              //* However since the business starts on a close , all the times before it are open
              //* So the open time is the START OF TOMMOROW
              //* ([--OPEN----CLOSED---now] -> [[here]---CLOSED---OPEN--])

              importantTime =
                  DateTime(tommorow.year, tommorow.month, tommorow.day);
            }
          } else {
            //* ----TOMMOROW NOT INVERSE----
            //* ([--CLOSED---OPEN---] -> [---OPEN---CLOSED--])
            if (todayInverse) {
              //* In this case , the important time is tommorows closing
              //* However since the business starts on a OPEN , all the times before it are CLOSED
              //* So the closing time is the START OF TOMMOROW
              //* ([--CLOSED----OPEN---now] -> [[]---[OPEN]---CLOSED--])
              importantTime =
                  DateTime(tommorow.year, tommorow.month, tommorow.day);
            } else if (!todayInverse) {
              //* In this case , the important time is tommorows open time

              //* ([--OPEN----CLOSED---now] -> [---[OPEN]---CLOSED--])
              importantTime = tommorowOpenTime;
            }
          }

          final parsedImportantTime =
              DateFormat('h:mm a').format(importantTime!);
          parsedText =
              "${open ? "Open" : "Closed"} · ${!open ? "Opens at" : "Closes at"} $parsedImportantTime tommorow ";

          inDepthParsedText =
              "This business is ${open ? "Open" : "Closed"} and will ${!open ? "Open at" : "Close at"} $parsedImportantTime tommorow ";
        } else {
          //* ---TOMMOROW IS A FULLY CLOSED DAY---
          if (todayInverse) {
            //* In this case , the important time is tommorows closing
            //* The business is closed for the whole day so
            //* ([--CLOSED----OPEN---now] -> [[]---ALL CLOSED---)
            importantTime =
                DateTime(tommorow.year, tommorow.month, tommorow.day);

            parsedText = "Open · Closes tommorow";
            inDepthParsedText =
                "This business is open for the rest of today and will close at he start of tommorow";
          } else if (!todayInverse) {
            //* No need to look futher than tommorow for an opening time
            parsedText = "Closed · Opens Soon";
            inDepthParsedText = "This business is closed and will open soon";
          }
        }
      } else {
        final parsedImportantTime = DateFormat('h:mm a').format(importantTime!);
        parsedText =
            "${open ? "Open" : "Closed"} · ${!open ? "Opens at" : "Closes at"} $parsedImportantTime ";

        inDepthParsedText =
            "This business is ${open ? "Open" : "Closed"} and will ${!open ? "Open at" : "Close at"} $parsedImportantTime ";
      }

      return (
        open: open,
        parsed: parsedText!,
        signTime: importantTime,
        indepthParsed: inDepthParsedText!
      );
    } else {
      if (openHours != null) {
        return (
          open: false,
          parsed: "Closed Today",
          signTime: null,
          indepthParsed: "This business is closed for today"
        );
      }
      return null;
    }
  }

  /// Returns the distance from this business to the user in <b>meters</b>
  double? getDistanceFromUser() {
    if (UserService.userLocation.value == null) {
      return null;
    }

    const distance = Distance();

    return distance(
            LatLng(UserService.userLocation.value![0],
                UserService.userLocation.value![1]),
            LatLng(location[0], location[1])) *
        (SearchServices.isMetric.value ? 1 : 1 / 1.60934);
  }

  /// Returns the distance from this business formatted in either miles or kilometers
  String getFormattedDistanceFromUser() {
    final distance = getDistanceFromUser();

    if (distance == null) {
      return "-";
    }

    final double km = distance / 1000;

    final double miles = kmToMiles(km);

    return "${(SearchServices.isMetric.value ? km : miles).toStringAsPrecision(2)} ${SearchServices.isMetric.value ? "km" : "mi"}";
  }

  factory MiniBusinessLocation.fromJson(Map<String, dynamic> json) {
    List<double> location = [...SearchPageGlobals.searchingLocation];
    final random = Random();
    location[0] +=
        (random.nextDouble() - 0.5) * 2 * SearchPageGlobals.searchRadius / 10;
    location[1] +=
        (random.nextDouble() - 0.5) * 2 * SearchPageGlobals.searchRadius / 10;

    Map openingtimes = {
      // "1": ["09:30", "22:30"],
      // "2": ["09:30", "22:30"],
      // "3": ["09:30", "22:30"],
      // "4": ["09:30", "22:30"],
      // "5": ["09:30", "22:30"],
      // "6": ["09:30", "22:30"],
      // "7": ["09:30", "22:30"]
    };

    for (String i in ["1", "2", "3", "4", "5", "6", "7"]) {
      final now = DateTime.now();
      final openTime =
          now.add(Duration(minutes: -1 * (random.nextInt(40) + 10)));
      final closingTime = openTime.add(Duration(minutes: random.nextInt(120)));

      final bool shouldNot = random.nextBool() && random.nextBool();

      if (shouldNot) {
        continue;
      }
      final list = [
        DateFormat("HH:mm").format(openTime),
        DateFormat("HH:mm").format(closingTime),
      ];

      // list.shuffle();

      openingtimes[i] = list;
    }

    return MiniBusinessLocation(
      locationId: json["business_location_id"],
      businessId: json["business_id"],
      name: json["business_name"],
      type: json["primary_type"],
      location: location,
      tags: List<int>.from(json["tags"]),
      address: json["address"],
      verified: json["verified"],
      openHours: openingtimes,
      averageRating: json["rating_average"],
      over18: json["over_18"],
      numRatings: json["rating_count"],
      thumbnailPath: json["thumbnail_path"],
      buildingNumber: json["building_number"],
    );
  }
}

class Business {
  const Business({
    required this.id,
    required this.name,
    required this.macroType,
    required this.locations,
    required this.primaryType,
    required this.owneremail,
    this.createdAt,
    this.website,
    this.links = const {},
    this.email,
    this.meanRating,
    this.services = const [],
    this.desc,
    this.secondaryTypes = const [],
    this.gasSafe = false,
    this.elecSafe = false,
    this.badges = const [],
    this.openToday = false,
    this.openHours,
    this.openDays,
    this.ratings = const [],
  });

  final String name;
  final String? createdAt;
  final String? website;
  final Map? links;
  final String? email;
  final double? meanRating;
  final List services;
  final String? desc;
  final String macroType;
  final List secondaryTypes;
  final bool gasSafe;
  final bool elecSafe;
  final List locations;
  final int primaryType;
  final List badges;
  final int id;
  final bool? openToday;
  final dynamic openHours;
  final dynamic openDays;
  final String owneremail;
  final List ratings;
}
