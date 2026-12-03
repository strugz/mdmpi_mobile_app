import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:mdmpi_mobile_app/features/collection/models/team_engagement.dart';

/// What the Head's day map is opened with: the day and its visits that carry
/// a location, in the order they were saved.
class TeamVisitMapArgs {
  const TeamVisitMapArgs({required this.day, required this.visits});

  final DateTime day;
  final List<TeamEngagement> visits;
}

/// One numbered pin on the day map.
class TeamVisitPin {
  const TeamVisitPin({
    required this.number,
    required this.visit,
    required this.position,
    required this.title,
    required this.snippet,
    required this.hue,
  });

  final int number;
  final TeamEngagement visit;
  final LatLng position;

  /// "1. Hospital A"
  final String title;

  /// "Collected · 9:41 AM"
  final String snippet;
  final double hue;
}

/// The pure part of the day map (pins, colours, bounds), kept out of the
/// widget so it is tested without a map.
abstract final class BTeamVisitMap {
  /// Marker hues, one per collector when the day shows everyone.
  static const _hues = [
    BitmapDescriptor.hueAzure,
    BitmapDescriptor.hueOrange,
    BitmapDescriptor.hueGreen,
    BitmapDescriptor.hueViolet,
    BitmapDescriptor.hueRose,
    BitmapDescriptor.hueYellow,
    BitmapDescriptor.hueCyan,
    BitmapDescriptor.hueMagenta,
  ];

  /// Visits without a location are left out; numbers follow [visits]' order.
  static List<TeamVisitPin> pins(List<TeamEngagement> visits) {
    final located = visits.where((v) => v.hasLocation).toList();
    final collectors = <String>[];
    for (final v in located) {
      if (!collectors.contains(v.collectorCode)) collectors.add(v.collectorCode);
    }
    return [
      for (var i = 0; i < located.length; i++)
        TeamVisitPin(
          number: i + 1,
          visit: located[i],
          position: LatLng(located[i].latitude!, located[i].longitude!),
          title: '${i + 1}. ${placeOf(located[i])}',
          snippet: [
            located[i].statusLabel,
            if (located[i].locationAt != null) timeLabel(located[i].locationAt!),
          ].where((s) => s.trim().isNotEmpty).join(' · '),
          hue: _hues[collectors.indexOf(located[i].collectorCode) % _hues.length],
        ),
    ];
  }

  /// The client the visit was for, else its code.
  static String placeOf(TeamEngagement v) => v.clientName.trim().isNotEmpty
      ? v.clientName.trim()
      : (v.clientCode.trim().isNotEmpty ? v.clientCode.trim() : 'Visit');

  /// "9:41 AM"
  static String timeLabel(DateTime at) => DateFormat('h:mm a').format(at);

  /// "Saved here · 9:41 AM · ±12 m"
  static String savedHereLabel(TeamEngagement v) => [
        'Saved here',
        if (v.locationAt != null) timeLabel(v.locationAt!),
        if (v.locationAccuracy != null) '±${v.locationAccuracy!.round()} m',
      ].join(' · ');

  /// The box around every pin; null when there are none.
  static LatLngBounds? bounds(List<TeamVisitPin> pins) {
    if (pins.isEmpty) return null;
    var south = pins.first.position.latitude, north = south;
    var west = pins.first.position.longitude, east = west;
    for (final p in pins.skip(1)) {
      final lat = p.position.latitude, lng = p.position.longitude;
      if (lat < south) south = lat;
      if (lat > north) north = lat;
      if (lng < west) west = lng;
      if (lng > east) east = lng;
    }
    return LatLngBounds(
        southwest: LatLng(south, west), northeast: LatLng(north, east));
  }
}
