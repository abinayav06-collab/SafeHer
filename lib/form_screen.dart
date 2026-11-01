import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'location_helper.dart';
import 'models.dart';
import 'route_service.dart';
import 'ui.dart';

/// Report an incident: type, location (searched or from GPS) and description.
class FormScreen extends StatefulWidget {
  const FormScreen({super.key});

  @override
  State<FormScreen> createState() => _FormScreenState();
}

class _FormScreenState extends State<FormScreen> {
  final _typeController = TextEditingController();
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();

  ({double lat, double lng})? _coords;
  List<LocationResult> _searchResults = [];
  bool _isSubmitting = false;
  bool _isFetchingLocation = false;
  Timer? _searchTimer;

  @override
  void dispose() {
    _searchTimer?.cancel();
    _typeController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _onLocationChanged(String text) {
    setState(() => _coords = null); // coordinates are invalid once the text changes
    _searchTimer?.cancel();
    if (text.length < 3) {
      setState(() => _searchResults = []);
      return;
    }
    _searchTimer = Timer(const Duration(milliseconds: 500), () async {
      try {
        final results = await searchLocation(text, limit: 5);
        if (mounted) setState(() => _searchResults = results);
      } catch (_) {
        if (mounted) setState(() => _searchResults = []);
      }
    });
  }

  void _selectLocation(LocationResult result) {
    _locationController.text = result.displayName;
    setState(() {
      _coords = (lat: result.lat, lng: result.lng);
      _searchResults = [];
    });
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _isFetchingLocation = true);
    try {
      if (!await ensureLocationPermission()) {
        showAlert('Permission Denied', 'Location access is needed to auto-fill the incident location.');
        return;
      }
      final position = await getCurrentPosition();
      final address = await reverseGeocode(position.latitude, position.longitude) ??
          '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
      if (!mounted) return;
      _locationController.text = address;
      setState(() {
        _coords = (lat: position.latitude, lng: position.longitude);
        _searchResults = [];
      });
    } catch (_) {
      showAlert('Error', 'Could not fetch your current location.');
    } finally {
      if (mounted) setState(() => _isFetchingLocation = false);
    }
  }

  Future<void> _submit() async {
    final type = _typeController.text.trim();
    final description = _descriptionController.text.trim();
    if (type.isEmpty || description.isEmpty) {
      showAlert('Missing Fields', 'Please fill in the incident type and description.');
      return;
    }
    final coords = _coords;
    if (coords == null) {
      showAlert('Missing Location',
          'Please search and select a location, or use your current location so we can map this incident.');
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await Supabase.instance.client.from(kReportTable).insert({
        kIncidentTypeColumn: type,
        'location': _locationController.text.isEmpty ? 'Unknown Location' : _locationController.text,
        'description': description,
        'lat': coords.lat,
        'lng': coords.lng,
      });
      if (!mounted) return;
      showAlert('Submitted', 'Thank you! Your report helps keep the community safe.');
      _typeController.clear();
      _descriptionController.clear();
      _locationController.clear();
      setState(() => _coords = null);
    } on PostgrestException catch (e) {
      debugPrint('Supabase insert error: ${e.message}');
      showAlert('Submission Failed', 'Could not submit your report right now.');
    } catch (e) {
      debugPrint('Unexpected error: $e');
      showAlert('Submission Error', 'An unexpected error occurred.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _field(Palette p, {required IconData icon, required Widget child}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(icon, size: 20, color: kGrey),
          const SizedBox(width: 10),
          Expanded(child: child),
        ]),
      );

  InputDecoration _decoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFFC7C7CC)),
        border: InputBorder.none,
      );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final label = TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.text);

    return SafeArea(
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Report Incident', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: p.text)),
            const SizedBox(height: 8),
            const Text('Help us keep the community safe.', style: TextStyle(fontSize: 16, color: kGrey)),
            const SizedBox(height: 32),

            Text('Incident Type', style: label),
            const SizedBox(height: 8),
            _field(
              p,
              icon: Icons.warning_amber_outlined,
              child: TextField(
                controller: _typeController,
                style: TextStyle(color: p.text),
                decoration: _decoration('e.g. Harassment, Robbery, Poor Lighting...'),
              ),
            ),
            const SizedBox(height: 24),

            Text('Incident Location', style: label),
            const SizedBox(height: 8),
            _field(
              p,
              icon: Icons.location_on_outlined,
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _locationController,
                    onChanged: _onLocationChanged,
                    style: TextStyle(color: p.text),
                    decoration: _decoration('Search address or area...'),
                  ),
                ),
                IconButton(
                  tooltip: 'Use current location',
                  onPressed: _isFetchingLocation ? null : _useCurrentLocation,
                  icon: _isFetchingLocation
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.navigation, size: 18, color: kBlue),
                ),
              ]),
            ),
            if (_coords != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  const Icon(Icons.check_circle, size: 14, color: kGreen),
                  const SizedBox(width: 6),
                  Text('📍 ${_coords!.lat.toStringAsFixed(4)}, ${_coords!.lng.toStringAsFixed(4)}',
                      style: const TextStyle(fontSize: 13, color: kGreen, fontWeight: FontWeight.w500)),
                ]),
              ),
            if (_searchResults.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 8),
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.border),
                ),
                child: Column(children: [
                  for (final item in _searchResults)
                    InkWell(
                      onTap: () => _selectLocation(item),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(children: [
                          const Icon(Icons.location_on, size: 14, color: kBlue),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(item.displayName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 14, color: p.dark ? const Color(0xFFE5E5EA) : p.text)),
                          ),
                        ]),
                      ),
                    ),
                ]),
              ),
            const SizedBox(height: 24),

            Text('Description', style: label),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(12)),
              child: TextField(
                controller: _descriptionController,
                minLines: 4,
                maxLines: 6,
                style: TextStyle(color: p.text),
                decoration: _decoration('Describe what happened in detail...'),
              ),
            ),
            const SizedBox(height: 28),

            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: kBlue,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(_isSubmitting ? 'Submitting...' : 'Submit Report',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
