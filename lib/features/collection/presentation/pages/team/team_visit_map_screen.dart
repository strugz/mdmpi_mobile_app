import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:iconsax/iconsax.dart';
import 'package:mdmpi_mobile_app/base/utils/constants/sizes.dart';
import 'package:mdmpi_mobile_app/base/utils/logger.dart';
import 'package:mdmpi_mobile_app/common/widgets/texts/b_map_location_link.dart';
import 'package:mdmpi_mobile_app/features/collection/helpers/collection_theme.dart';
import 'package:mdmpi_mobile_app/features/collection/helpers/team_visit_map.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/calendar/widgets/calendar_day_heading.dart';

/// The Head's day map: where each of the day's visits was saved, one
/// numbered pin per visit, with the list underneath. Opened from Team
/// Activity with [TeamVisitMapArgs]. Android only (Google Maps).
class TeamVisitMapScreen extends StatefulWidget {
  const TeamVisitMapScreen({super.key, this.args});

  /// Defaults to `Get.arguments`.
  final TeamVisitMapArgs? args;

  @override
  State<TeamVisitMapScreen> createState() => _TeamVisitMapScreenState();
}

class _TeamVisitMapScreenState extends State<TeamVisitMapScreen> {
  late final TeamVisitMapArgs _args =
      widget.args ?? Get.arguments as TeamVisitMapArgs;
  late final List<TeamVisitPin> _pins = BTeamVisitMap.pins(_args.visits);
  late final Set<Marker> _markers = {
    for (final p in _pins)
      Marker(
        markerId: MarkerId(p.visit.key),
        position: p.position,
        icon: BitmapDescriptor.defaultMarkerWithHue(p.hue),
        infoWindow: InfoWindow(title: p.title, snippet: p.snippet),
      ),
  };
  GoogleMapController? _map;

  Future<void> _onMapCreated(GoogleMapController map) async {
    _map = map;
    final bounds = BTeamVisitMap.bounds(_pins);
    if (bounds == null || _pins.length < 2) return;
    // Fitting before the map has its size throws on Android; wait a frame.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    try {
      await map.animateCamera(CameraUpdate.newLatLngBounds(bounds, 64));
    } catch (e) {
      logDebug('TeamVisitMapScreen: could not fit pins: $e');
    }
  }

  Future<void> _focus(TeamVisitPin pin) async {
    final map = _map;
    if (map == null) return;
    await map.animateCamera(CameraUpdate.newLatLngZoom(pin.position, 17));
    await map.showMarkerInfoWindow(MarkerId(pin.visit.key));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('Visits · ${CalendarDayHeading.label(_args.day)}'),
      ),
      body: _pins.isEmpty
          ? const Center(child: Text('No visit on this day has a location.'))
          : Column(
              children: [
                Expanded(
                  child: GoogleMap(
                    initialCameraPosition: CameraPosition(
                        target: _pins.first.position, zoom: 16),
                    markers: _markers,
                    onMapCreated: _onMapCreated,
                    myLocationButtonEnabled: false,
                    mapToolbarEnabled: false,
                  ),
                ),
                SafeArea(
                  top: false,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * 0.38),
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding:
                          const EdgeInsets.symmetric(vertical: BSizes.sm),
                      itemCount: _pins.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final p = _pins[i];
                        return ListTile(
                          key: ValueKey('team-visit-pin-${p.visit.key}'),
                          dense: true,
                          onTap: () => _focus(p),
                          leading: CircleAvatar(
                            radius: 14,
                            backgroundColor: HSVColor.fromAHSV(1, p.hue, 0.7, 0.9)
                                .toColor(),
                            child: Text('${p.number}',
                                style: theme.textTheme.labelMedium
                                    ?.copyWith(color: Colors.white)),
                          ),
                          title: Text(BTeamVisitMap.placeOf(p.visit),
                              overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            [p.visit.collectorLabel, p.snippet]
                                .where((s) => s.isNotEmpty)
                                .join(' · '),
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: BCollectionColors.inkMuted),
                          ),
                          trailing: IconButton(
                            tooltip: 'Open in Google Maps',
                            icon: const Icon(Iconsax.export_3, size: 18),
                            onPressed: () => BMapLocationLink.openInGoogleMaps(
                                p.position.latitude, p.position.longitude),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
