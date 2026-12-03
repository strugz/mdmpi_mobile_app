import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mdmpi_mobile_app/base/utils/result.dart';
import 'package:mdmpi_mobile_app/base/utils/theme/theme.dart';
import 'package:mdmpi_mobile_app/features/collection/helpers/team_visit_map.dart';
import 'package:mdmpi_mobile_app/features/collection/models/team_engagement.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/controllers/team_activity_controller.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/team/team_activity_screen.dart';

/// The Head sees where each visit was saved (Team Activity): the location
/// line under each entry, the day map's pins, and why a visit has none.

TeamEngagement _visit(int id,
        {String collector = 'EMP1',
        String client = 'Hospital A',
        double? lat,
        double? lng,
        String? status,
        DateTime? at,
        double? accuracy,
        String kind = 'Engagement'}) =>
    TeamEngagement(
      kind: kind,
      id: id,
      collectorCode: collector,
      collectorName: collector == 'EMP1' ? 'Juan Reyes' : 'Maria Santos',
      clientCode: 'NCR-$id',
      clientName: client,
      activityType: kind == 'Deposit' ? 'Deposit' : 'Field',
      status: kind == 'Deposit' ? '' : 'Collected',
      amount: 100,
      date: '2026-09-25',
      latitude: lat,
      longitude: lng,
      locationAccuracy: accuracy,
      locationAt: at,
      locationStatus: status,
    );

void main() {
  group('TeamEngagement location', () {
    test('reads the location keys the server sends', () {
      final e = TeamEngagement.fromJson({
        'Kind': 'Engagement',
        'Id': 7,
        'CollectorCode': 'EMP1',
        'Latitude': 14.5547,
        'Longitude': 121.0244,
        'LocationAccuracy': 12.5,
        'LocationAt': '2026-12-03T09:41:00',
        'LocationStatus': 'OK',
      });
      expect(e.hasLocation, isTrue);
      expect(e.latitude, 14.5547);
      expect(e.longitude, 121.0244);
      expect(e.locationAccuracy, 12.5);
      expect(e.locationAt, DateTime(2026, 12, 3, 9, 41));
      expect(e.locationNote, isNull);
    });

    test('an older server sends none: no location, no note', () {
      final e = TeamEngagement.fromJson(
          {'Kind': 'Engagement', 'Id': 7, 'CollectorCode': 'EMP1'});
      expect(e.hasLocation, isFalse);
      expect(e.locationAt, isNull);
      expect(e.locationNote, isNull);
    });

    test('says in plain words why there is no location', () {
      expect(_visit(1, status: 'OFF').locationNote, 'Location was off');
      expect(_visit(1, status: 'DENIED').locationNote, 'Location not allowed');
      expect(_visit(1, status: 'UNAVAILABLE').locationNote, 'No location');
      expect(_visit(1, status: 'OK').locationNote, 'No location',
          reason: 'OK without coordinates is still no location');
    });
  });

  group('BTeamVisitMap', () {
    final visits = [
      _visit(1, lat: 14.50, lng: 121.00, at: DateTime(2026, 9, 25, 9, 5)),
      _visit(2, status: 'OFF'),
      _visit(3,
          collector: 'EMP2',
          client: 'Hospital B',
          lat: 14.60,
          lng: 121.10,
          at: DateTime(2026, 9, 25, 13, 30)),
      _visit(4, client: '', lat: 14.55, lng: 120.95),
    ];

    test('numbers only the located visits, in the order given', () {
      final pins = BTeamVisitMap.pins(visits);
      expect(pins.map((p) => p.visit.id), [1, 3, 4]);
      expect(pins.map((p) => p.number), [1, 2, 3]);
      expect(pins[0].title, '1. Hospital A');
      expect(pins[0].snippet, 'Collected · 9:05 AM');
      expect(pins[2].title, '3. NCR-4', reason: 'no client name: its code');
    });

    test('one colour per collector', () {
      final pins = BTeamVisitMap.pins(visits);
      expect(pins[0].hue, pins[2].hue, reason: 'both Juan');
      expect(pins[0].hue, isNot(pins[1].hue), reason: 'Juan vs Maria');
    });

    test('the bounds hold every pin', () {
      final b = BTeamVisitMap.bounds(BTeamVisitMap.pins(visits))!;
      expect(b.southwest, const LatLng(14.50, 120.95));
      expect(b.northeast, const LatLng(14.60, 121.10));
      expect(BTeamVisitMap.bounds(const []), isNull);
    });

    test('the saved-here line', () {
      expect(
          BTeamVisitMap.savedHereLabel(_visit(1,
              lat: 1, lng: 1, at: DateTime(2026, 9, 25, 9, 41), accuracy: 12.4)),
          'Saved here · 9:41 AM · ±12 m');
      expect(BTeamVisitMap.savedHereLabel(_visit(1, lat: 1, lng: 1)),
          'Saved here');
    });
  });

  group('Team Activity screen', () {
    tearDown(Get.reset);

    Future<TeamActivityController> pump(WidgetTester tester,
        {required List<TeamEngagement> rows, bool mapSupported = true}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final controller = TeamActivityController(
        now: () => DateTime(2026, 9, 25, 10),
        members: () async => Result.success(const []),
        mapSupported: mapSupported,
        load: ({required from, required to, collector}) async =>
            Result.success(TeamActivityFeed(
                from: '2026-09-01', to: '2026-09-30', engagements: rows)),
      );
      Get.put(controller);
      await tester.pumpWidget(MaterialApp(
          theme: BAppTheme.lightTheme, home: const TeamActivityScreen()));
      await tester.pumpAndSettle();
      return controller;
    }

    final located = _visit(1,
        lat: 14.55, lng: 121.02, at: DateTime(2026, 9, 25, 9, 41), accuracy: 12);
    final off = _visit(2, status: 'OFF');
    final deposit = _visit(3, kind: 'Deposit');

    testWidgets('each entry says where it was saved, or why not',
        (tester) async {
      final controller =
          await pump(tester, rows: [located, off, deposit]);

      expect(
          find.descendant(
              of: find.byKey(const ValueKey('team-visit-location-Engagement:1')),
              matching: find.text('Saved here · 9:41 AM · ±12 m')),
          findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('team-visit-location-Engagement:2')),
              matching: find.text('Location was off')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('team-visit-location-Deposit:3')),
          findsNothing,
          reason: 'a deposit carries no location');
      expect(controller.mappable(DateTime(2026, 9, 25)).map((e) => e.id), [1]);
      expect(find.byKey(const ValueKey('team-day-map')), findsOneWidget);
    });

    testWidgets('no Map button when no visit that day has a location',
        (tester) async {
      await pump(tester, rows: [off, deposit]);
      expect(find.byKey(const ValueKey('team-day-map')), findsNothing);
    });

    testWidgets('no Map button where Google Maps is not available',
        (tester) async {
      await pump(tester, rows: [located], mapSupported: false);
      expect(find.byKey(const ValueKey('team-day-map')), findsNothing);
      expect(find.text('Saved here · 9:41 AM · ±12 m'), findsOneWidget,
          reason: 'the link still opens Google Maps in the browser');
    });
  });

  test('mappable lists the day\'s located visits in the order they were saved',
      () {
    final controller = TeamActivityController(
      now: () => DateTime(2026, 9, 25, 10),
      members: () async => Result.success(const []),
      mapSupported: true,
      load: ({required from, required to, collector}) async =>
          Result.success(TeamActivityFeed.empty),
    );
    controller.engagements.assignAll([
      _visit(1, lat: 1, lng: 1, at: DateTime(2026, 9, 25, 15)),
      _visit(2, status: 'DENIED'),
      _visit(3, lat: 2, lng: 2, at: DateTime(2026, 9, 25, 8)),
    ]);
    expect(controller.mappable(DateTime(2026, 9, 25)).map((e) => e.id), [3, 1]);
  });
}
