import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:nextfind/helpers/debug_options.dart';
import 'dart:convert';
import 'package:nextfind/helpers/logger.dart';

class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.connectionTimeout =
        const Duration(seconds: 20); // increase wait time
    return client;
  }
}

abstract class Networking {
  static const serverUrl = 'http://0.0.0.0:8000';


  

  static toJson(source) {
    return jsonDecode(source);
  }

  static Future<http.Response> apiGet(
    String endpoint, {
    Map<String, dynamic> params = const {},
    headers = const {},
  }) async {
    // 1. Clean endpoint leading slash
    final cleanEndpoint =
        endpoint.startsWith('/') ? endpoint.substring(1) : endpoint;

    // 2. Parse base URI to safely extract authority and port
    final baseUri = Uri.parse(serverUrl);

    // 3. Convert query parameter values to strings or string lists
    final formattedParams = params.map((key, value) {
      if (value is List) {
        return MapEntry(key, value.map((e) => e.toString()).toList());
      }
      return MapEntry(key, value?.toString() ?? '');
    });

    // 4. Construct valid Uri
    final uri = Uri(
      scheme: baseUri.scheme,
      host: baseUri.host,
      port: baseUri.port,
      path: '/$cleanEndpoint',
      queryParameters: formattedParams.isEmpty ? null : formattedParams,
    );

    final response = await http.get(uri, headers: headers);

    if (!response.toString().startsWith("2")) {
      log.e(
          "API CALL ERROR from GET $endpoint || ${response.statusCode} params : $params headers : $headers ||${jsonDecode(response.body)}");
    }

    return response;
  }

  static Future<http.Response> apiPost(
    String endpoint, {
    Map<String, dynamic> params = const {},
    Map<String, String> headers = const {
      'Content-Type': 'application/json',
    },
  }) async {
    final cleanEndpoint =
        endpoint.startsWith('/') ? endpoint.substring(1) : endpoint;
    final url = Uri.parse('$serverUrl/$cleanEndpoint');

    final response = await http.post(
      url,
      headers: headers,
      body: jsonEncode(params),
    );

    if (!response.toString().startsWith("2")) {
      log.e(
          "Error URL $url || ${response.statusCode} ${jsonDecode(response.body)}");
    }

    return response;
  }

  static Future<bool> testPing() async {
    final response = await apiGet("main");
    return response.statusCode == 200;
  }

  static Future<bool> hasNetwork() async {
    final result = await Connectivity().checkConnectivity();
    return result != ConnectivityResult.none;
  }

  static Future<bool> hasInternet() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isOnline() async {
    if (NextfindDebugOptions.keepIsOnlineAsTrue) return true;
    return ((await hasInternet()) && (await hasNetwork()));
  }

  static String getFullImageUrl(String? url) {
    final retStr = '$serverUrl/image/$url';

    return retStr;
  }
}
