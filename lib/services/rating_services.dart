import 'dart:convert';

import 'package:nextfind/helpers/networking.dart';
import 'package:nextfind/helpers/logger.dart';
import 'package:nextfind/helpers/load_files.dart';
import 'package:nextfind/helpers/debug_options.dart';
import 'package:nextfind/models/rating_models.dart';

class RatingServices {
  static Map<int, Rating> cachedRatings = {};

  static storeTestRatingData() async {
    if (cachedRatings != {} || !NextfindDebugOptions.useTestRatingsData) {
      return;
    }

    final List allRatingsData =
        await Loadfiles.loadJsonFile("assets/testdata/ratings_data.json");

    for (final ratingData in allRatingsData) {
      final rating = Rating.fromJson(ratingData);

      cachedRatings[rating.id] = rating;
    }
  }

  static Future<Rating> getRatingFromId(int id) async {
    if (NextfindDebugOptions.useTestRatingsData) {
      await storeTestRatingData();
    }
    if (cachedRatings.containsKey(id)) {
      return cachedRatings[id]!;
    } else {
      final rating = await getRatingRequest([id]);

      cachedRatings[rating.id] = rating;

      return rating;
    }
  }

  //* Api calling functions
  static Future<Rating> getRatingRequest(List<int> ids) async {
    final response = await Networking.apiGet("ENPODINT UNIMPLEMETED");

    if (response.statusCode != 200) {
      log.e("Error getting rating ids $ids , ${response.body}");
    }

    final data = jsonDecode(response.body);

    return Rating.fromJson(data);
  }
}
