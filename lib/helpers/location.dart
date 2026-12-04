import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:http/http.dart' as http;

class LocationSuggestion {
  const LocationSuggestion(
      {required this.locationString, required this.latLng});

  final String locationString;
  final List<double> latLng;
}

Future<List<LatLng>?> getLocationSuggestions(String query) async {
  const randomThingy = "c3cedb1eb7154154936cba8a5b60fb0b";
  final encodedQuery = Uri.encodeComponent(query);

  final url = Uri.parse(
    'https://api.geoapify.com/v1/geocode/autocomplete?text=$encodedQuery&limit=5&format=json&apiKey=$randomThingy',
  );

  http.get(url);

  List<geocoding.Location> locations =
      await geocoding.locationFromAddress(query);
}

Future<void> openDefaultMap(
    double latitude, double longitude, String label) async {
  // The 'geo' scheme automatically triggers the user's default map app
  // The query parameter (?q=...) sets a pin and a label for the location
  final String googleMapsString =
      'geo:$latitude,$longitude?q=$latitude,$longitude($label)';
  final Uri uri = Uri.parse(googleMapsString);

  if (await canLaunchUrl(uri)) {
    await launchUrl(uri);
  } else {
    // Fallback to a universal web link if the device doesn't support geo intents
    final Uri fallbackUri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude');
    if (await canLaunchUrl(fallbackUri)) {
      await launchUrl(fallbackUri, mode: LaunchMode.externalApplication);
    } else {
      throw 'Could not launch map.';
    }
  }
}
