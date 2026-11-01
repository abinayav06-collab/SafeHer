import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../models.dart';
import '../ui.dart';
import 'route_results.dart';
import 'search_input.dart';

const List<({String value, String label, IconData icon, String desc})> kRouteTypes = [
  (value: 'balanced', label: 'Balanced', icon: Icons.eco_outlined, desc: 'Equal priority'),
  (value: 'fastest', label: 'Fastest', icon: Icons.bolt, desc: 'Time priority'),
  (value: 'shortest', label: 'Shortest', icon: Icons.straighten, desc: 'Distance priority'),
];

/// Bottom sheet over the map: search, route type, actions and results.
class ControlPanel extends StatelessWidget {
  final String sourceText;
  final String destText;
  final ValueChanged<String> onSourceTextChange;
  final ValueChanged<String> onDestTextChange;
  final ValueChanged<LocationResult> onSourceSelect;
  final ValueChanged<LocationResult> onDestSelect;
  final VoidCallback onUseCurrentLocation;
  final String routeType;
  final VoidCallback onRouteTypeChange;
  final VoidCallback onFindRoute;
  final VoidCallback onReset;
  final List<ScoredRoute> results;
  final int selectedRouteIndex;
  final ValueChanged<int> onRouteSelect;
  final bool isLoading;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final LatLng? sourceLocation;
  final String? incidentWarning;
  final VoidCallback onLiveShare;

  const ControlPanel({
    super.key,
    required this.sourceText,
    required this.destText,
    required this.onSourceTextChange,
    required this.onDestTextChange,
    required this.onSourceSelect,
    required this.onDestSelect,
    required this.onUseCurrentLocation,
    required this.routeType,
    required this.onRouteTypeChange,
    required this.onFindRoute,
    required this.onReset,
    required this.results,
    required this.selectedRouteIndex,
    required this.onRouteSelect,
    required this.isLoading,
    required this.isExpanded,
    required this.onToggleExpand,
    required this.sourceLocation,
    required this.incidentWarning,
    required this.onLiveShare,
  });

  Widget _sectionLabel(Palette p, IconData icon, Color color, String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Row(children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.subtext, letterSpacing: 0.4)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final currentType = kRouteTypes.firstWhere((t) => t.value == routeType, orElse: () => kRouteTypes.first);
    final maxHeight = MediaQuery.of(context).size.height * (isExpanded ? 0.78 : 0.4);

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: BoxDecoration(
          color: p.panel,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 16)],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header / drag handle
            InkWell(
              onTap: onToggleExpand,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                child: Column(children: [
                  Container(
                    width: 36,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: p.dark ? const Color(0x33FFFFFF) : const Color(0x26000000),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Row(children: [
                      Container(
                        width: 32,
                        height: 32,
                        margin: const EdgeInsets.only(right: 10),
                        decoration: BoxDecoration(color: kBlue, borderRadius: BorderRadius.circular(8)),
                        child: const Icon(Icons.navigation, size: 16, color: Colors.white),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('SafeHer',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: p.text, letterSpacing: -0.4)),
                        Text('Safe route planning', style: TextStyle(fontSize: 12, color: p.subtext)),
                      ]),
                    ]),
                    Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(color: Color(0x1F767680), shape: BoxShape.circle),
                      child: Icon(isExpanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up,
                          size: 20, color: kGrey),
                    ),
                  ]),
                ]),
              ),
            ),
            if (isExpanded)
              Flexible(
                child: SingleChildScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 34),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _sectionLabel(p, Icons.navigation, kGreen, 'SOURCE'),
                    Container(
                      decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(12)),
                      child: SearchInput(
                        placeholder: 'Search starting point',
                        iconColor: kGreen,
                        value: sourceText,
                        onChangeValue: onSourceTextChange,
                        onSelect: onSourceSelect,
                        onUseCurrentLocation: onUseCurrentLocation,
                      ),
                    ),
                    _sectionLabel(p, Icons.flag, kRed, 'DESTINATION'),
                    Container(
                      decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(12)),
                      child: SearchInput(
                        placeholder: 'Search destination',
                        iconColor: kRed,
                        value: destText,
                        onChangeValue: onDestTextChange,
                        onSelect: onDestSelect,
                        nearbySourceLocation: sourceLocation,
                      ),
                    ),
                    _sectionLabel(p, Icons.tune, kGrey, 'ROUTE TYPE'),
                    InkWell(
                      onTap: onRouteTypeChange,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(12)),
                        child: Row(children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: kBlue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(currentType.icon, size: 18, color: kBlue),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(currentType.label,
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: p.text)),
                              Text(currentType.desc, style: TextStyle(fontSize: 12, color: p.subtext)),
                            ]),
                          ),
                          const Icon(Icons.chevron_right, size: 20, color: Color(0xFFC7C7CC)),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: isLoading ? null : onFindRoute,
                          style: FilledButton.styleFrom(
                            backgroundColor: kBlue,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: isLoading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.explore, size: 18),
                          label: Text(isLoading ? 'Working…' : 'Find Route',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      InkWell(
                        onTap: onReset,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: p.dark ? const Color(0x1AFFFFFF) : const Color(0x1F767680),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.undo, size: 18, color: p.subtext),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: onLiveShare,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: kGreen.withValues(alpha: p.dark ? 0.15 : 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.location_on, size: 16, color: kGreen),
                          SizedBox(width: 6),
                          Text('Live Share',
                              style: TextStyle(color: kGreen, fontSize: 14, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                    if (incidentWarning != null)
                      Container(
                        margin: const EdgeInsets.only(top: 16),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: kRed.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(children: [
                          const Icon(Icons.warning, size: 20, color: kRed),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(incidentWarning!,
                                style: const TextStyle(
                                    color: kRed, fontSize: 13, fontWeight: FontWeight.w600, height: 1.4)),
                          ),
                        ]),
                      ),
                    RouteResults(
                      routes: results,
                      selectedRouteIndex: selectedRouteIndex,
                      onRouteSelect: onRouteSelect,
                    ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
