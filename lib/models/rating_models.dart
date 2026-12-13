import 'dart:typed_data';

class Rating {
  const Rating(
      {required this.id,
      required this.rating,
      required this.weight,
      required this.userId,
      required this.locationId,
      required this.time,
      this.review});

  final int rating;
  final double weight;
  final String userId;
  final String locationId;
  final DateTime time;
  final int id;
  final String? review;

  factory Rating.fromJson(Map<String, dynamic> json) {
    final int thingy = json["rating"];
    
    return Rating(
        id: json["id"],
        locationId: json["location_id"],
        userId: json["user_id"],
        weight: json["weight"] as double,
        // rating: double.parse(json["rating"]),
        rating: thingy,
        time: DateTime.parse(json["created_at"]),
        review: json["review"]);
  }
}
