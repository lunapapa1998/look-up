import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/trip.dart';

abstract class TripsApi {
  Future<List<Trip>> fetchTrips();
}

/// Reads `/api/trips`, which only the public-data snapshot serves.
class HttpTripsApi implements TripsApi {
  HttpTripsApi(this.baseUrl, {required this.client});

  final String baseUrl;
  final http.Client client;

  @override
  Future<List<Trip>> fetchTrips() async {
    final response = await client
        .get(Uri.parse('$baseUrl/api/trips'))
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw http.ClientException('trips ${response.statusCode}');
    }
    final body = json.decode(response.body) as Map<String, dynamic>;
    return [
      for (final trip in body['trips'] as List<dynamic>)
        Trip.fromJson(trip as Map<String, dynamic>),
    ];
  }
}
