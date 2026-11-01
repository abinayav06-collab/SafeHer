import 'package:flutter/material.dart';

import 'form_screen.dart';
import 'map_screen.dart';
import 'profile_screen.dart';
import 'sos_service.dart';
import 'ui.dart';

/// Three tabs (Form / Map / Profile) with a raised round Map button in the middle.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final SosService _sos = SosService();
  int _tab = 1; // open on the map

  @override
  void initState() {
    super.initState();
    _sos.start();
  }

  @override
  void dispose() {
    _sos.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      backgroundColor: p.background,
      // IndexedStack keeps each tab alive, so the map isn't rebuilt when switching tabs.
      body: IndexedStack(
        index: _tab,
        children: const [FormScreen(), MapScreen(), ProfileScreen()],
      ),
      bottomNavigationBar: _NavBar(index: _tab, onChanged: (i) => setState(() => _tab = i)),
    );
  }
}

class _NavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChanged;
  const _NavBar({required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final bottomInset = MediaQuery.of(context).padding.bottom;

    Widget item(int i, IconData active, IconData inactive, String label) {
      final selected = index == i;
      return Expanded(
        child: InkWell(
          onTap: () => onChanged(i),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? active : inactive, size: 24, color: selected ? kBlue : p.navInactive),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? kBlue : p.navInactive,
                  )),
            ],
          ),
        ),
      );
    }

    return Container(
      height: 80 + bottomInset,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: p.navBar,
        border: Border(top: BorderSide(color: p.navBorder)),
      ),
      child: Row(
        children: [
          item(0, Icons.description, Icons.description_outlined, 'Form'),
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(1),
              behavior: HitTestBehavior.opaque,
              child: Transform.translate(
                offset: const Offset(0, -18),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: index == 1 ? kBlue : kGrey,
                        border: Border.all(color: p.navBar, width: 4),
                        boxShadow: const [
                          BoxShadow(color: Color(0x33000000), blurRadius: 5, offset: Offset(0, 4)),
                        ],
                      ),
                      child: const Icon(Icons.map, size: 28, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text('Map',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: index == 1 ? FontWeight.w700 : FontWeight.w500,
                          color: index == 1 ? kBlue : p.navInactive,
                        )),
                  ],
                ),
              ),
            ),
          ),
          item(2, Icons.person, Icons.person_outline, 'Profile'),
        ],
      ),
    );
  }
}
