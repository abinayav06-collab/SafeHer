import 'package:flutter/material.dart';

import '../models.dart';
import '../ui.dart';

/// Cards listing each route with distance, time, score and a safety analysis.
class RouteResults extends StatelessWidget {
  final List<ScoredRoute> routes;
  final int selectedRouteIndex;
  final ValueChanged<int> onRouteSelect;

  const RouteResults({
    super.key,
    required this.routes,
    required this.selectedRouteIndex,
    required this.onRouteSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (routes.isEmpty) return const SizedBox.shrink();
    final p = Palette.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 10),
            child: Row(children: [
              const Icon(Icons.analytics, size: 14, color: kGrey),
              const SizedBox(width: 6),
              Text('ROUTE RESULTS',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.subtext, letterSpacing: 0.4)),
            ]),
          ),
          for (var i = 0; i < routes.length; i++) _card(context, p, routes[i], i),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, Palette p, ScoredRoute route, int i) {
    final isBest = i == 0;
    final isSelected = i == selectedRouteIndex;
    final color = i < kRouteColors.length ? kRouteColors[i] : kBlue;
    final statusColor = route.isUnsafe ? kRed : kGreen;

    Widget stat(String value, String label) => Expanded(
          child: Column(children: [
            Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.text)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 11, color: kGrey, fontWeight: FontWeight.w500)),
          ]),
        );
    Widget divider() => Container(width: 0.5, height: 28, color: p.border);

    return GestureDetector(
      onTap: () => onRouteSelect(i),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isSelected ? color : p.border, width: isSelected ? 1.5 : 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isBest && !route.isUnsafe)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(6)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.star, size: 10, color: Colors.white),
                  SizedBox(width: 4),
                  Text('RECOMMENDED · SHORTEST & SAFEST',
                      style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
                ]),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(children: [
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                    Flexible(
                      child: Text(route.routeLabel,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: p.text)),
                    ),
                  ]),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(route.isUnsafe ? Icons.warning : Icons.verified_user, size: 10, color: statusColor),
                    const SizedBox(width: 4),
                    Text(route.isUnsafe ? 'UNSAFE • ${route.unsafeReason}' : 'SAFE',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: statusColor, letterSpacing: 0.5)),
                  ]),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(children: [
              stat('#${i + 1}', 'Rank'),
              divider(),
              stat((route.distance / 1000).toStringAsFixed(1), 'km'),
              divider(),
              stat((route.duration / 60).toStringAsFixed(0), 'min'),
              divider(),
              stat(route.score.toStringAsFixed(2), 'Score'),
            ]),
            if (isSelected)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: p.dark ? 0.15 : 0.07),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: statusColor.withValues(alpha: 0.2), width: 0.5),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(route.isUnsafe ? Icons.warning : Icons.verified_user, size: 14, color: statusColor),
                    const SizedBox(width: 6),
                    Text('Safety Analysis',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: statusColor)),
                  ]),
                  const SizedBox(height: 6),
                  Text(route.safetyDetail,
                      style: TextStyle(fontSize: 13, height: 1.4, color: p.dark ? const Color(0xFFE5E5EA) : const Color(0xFF3C3C43))),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}
