import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme_controller.dart';
import 'ui.dart';

/// Personal details, emergency contact for shake-to-SOS and the dark mode switch.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _sosNumber = TextEditingController();
  bool _sosEnabled = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _sosNumber.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _name.text = prefs.getString('user_name') ?? '';
        _phone.text = prefs.getString('user_phone') ?? '';
        _address.text = prefs.getString('user_address') ?? '';
        _sosNumber.text = prefs.getString('sos_number') ?? '';
        _sosEnabled = prefs.getString('sos_enabled') != 'false';
      });
    } catch (e) {
      debugPrint('Failed to load profile data: $e');
    }
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_name', _name.text);
      await prefs.setString('user_phone', _phone.text);
      await prefs.setString('user_address', _address.text);
      await prefs.setString('sos_number', _sosNumber.text);
      await prefs.setString('sos_enabled', _sosEnabled.toString());
      if (mounted) showAlert('Success', 'Profile saved successfully.', context: context);
    } catch (e) {
      debugPrint('Failed to save profile data: $e');
      if (mounted) showAlert('Error', 'Failed to save profile. Try again.', context: context);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _toggleSos(bool value) async {
    setState(() => _sosEnabled = value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('sos_enabled', value.toString());
    } catch (e) {
      debugPrint('Failed to save SOS toggle: $e');
    }
  }

  Widget _field(Palette p, IconData icon, String hint, TextEditingController controller,
      {TextInputType? keyboard, bool enabled = true, Color? iconColor, Color? hintColor, Color? background}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: background ?? p.field, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(icon, size: 20, color: iconColor ?? kGrey),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: controller,
            enabled: enabled,
            keyboardType: keyboard,
            style: TextStyle(color: p.text),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: hintColor ?? const Color(0xFFC7C7CC)),
              border: InputBorder.none,
            ),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final sectionTitle = TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: p.text);

    return SafeArea(
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Safety Profile', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: p.text)),
            const SizedBox(height: 8),
            const Text('Your details & emergency contacts.', style: TextStyle(fontSize: 16, color: kGrey)),
            const SizedBox(height: 32),

            // Dark mode
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Row(children: [
                Icon(Icons.dark_mode, size: 20, color: p.dark ? kBlue : kGrey),
                const SizedBox(width: 10),
                Text('Dark Mode', style: sectionTitle),
              ]),
              Switch(value: p.dark, onChanged: (_) => themeController.toggle()),
            ]),
            const SizedBox(height: 32),

            Text('Personal Details', style: sectionTitle),
            const SizedBox(height: 16),
            _field(p, Icons.person_outline, 'Full Name', _name),
            _field(p, Icons.call_outlined, 'Your Phone Number', _phone, keyboard: TextInputType.phone),
            _field(p, Icons.home_outlined, 'Home Address', _address),
            const SizedBox(height: 20),

            // SOS
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Row(children: [
                Icon(Icons.warning, size: 24, color: kRed),
                SizedBox(width: 8),
                Text('SOS Emergency Contact',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: kRed)),
              ]),
              Switch(value: _sosEnabled, activeThumbColor: Colors.white, activeTrackColor: kRed, onChanged: _toggleSos),
            ]),
            const SizedBox(height: 8),
            const Text(
              'When enabled, shaking your phone will automatically open the SMS app with an emergency message.',
              style: TextStyle(fontSize: 13, color: kGrey, height: 1.4),
            ),
            const SizedBox(height: 16),
            Opacity(
              opacity: _sosEnabled ? 1 : 0.5,
              child: _field(
                p,
                Icons.medical_services_outlined,
                'Emergency Number (e.g. +91 9876543210)',
                _sosNumber,
                keyboard: TextInputType.phone,
                enabled: _sosEnabled,
                iconColor: kRed,
                hintColor: p.dark ? const Color(0xFFAA3444) : const Color(0xFFFFB3B8),
                background: p.dark ? const Color(0xFF2A1215) : const Color(0xFFFFF0F1),
              ),
            ),
            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isSaving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: kBlue,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(_isSaving ? 'Saving...' : 'Save Profile',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
