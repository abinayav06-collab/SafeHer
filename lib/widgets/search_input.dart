import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../models.dart';
import '../route_service.dart';
import '../ui.dart';

/// Text box with place suggestions (Nominatim) shown right below it.
class SearchInput extends StatefulWidget {
  final String placeholder;
  final Color iconColor;
  final ValueChanged<LocationResult> onSelect;
  final String value;
  final ValueChanged<String> onChangeValue;
  final VoidCallback? onUseCurrentLocation;

  /// When set and the box is empty, focusing it suggests towns near this point.
  final LatLng? nearbySourceLocation;

  const SearchInput({
    super.key,
    required this.placeholder,
    required this.iconColor,
    required this.onSelect,
    required this.value,
    required this.onChangeValue,
    this.onUseCurrentLocation,
    this.nearbySourceLocation,
  });

  @override
  State<SearchInput> createState() => _SearchInputState();
}

class _SearchInputState extends State<SearchInput> {
  late final TextEditingController _controller = TextEditingController(text: widget.value);
  final FocusNode _focus = FocusNode();
  Timer? _debounce;
  List<LocationResult> _suggestions = [];
  bool _loading = false;
  bool _showSuggestions = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(SearchInput old) {
    super.didUpdateWidget(old);
    // The parent can change the text (current location, map tap, reset).
    if (widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onFocusChange() async {
    if (!_focus.hasFocus) return;
    if (_suggestions.isNotEmpty) {
      setState(() => _showSuggestions = true);
    } else if (widget.value.isEmpty && widget.nearbySourceLocation != null) {
      setState(() => _loading = true);
      try {
        final near = await suggestNearbyDestinations(
            widget.nearbySourceLocation!.latitude, widget.nearbySourceLocation!.longitude);
        if (!mounted) return;
        setState(() {
          _suggestions = near;
          _showSuggestions = near.isNotEmpty;
        });
      } catch (e) {
        debugPrint('Error fetching nearby suggestions: $e');
      } finally {
        if (mounted) setState(() => _loading = false);
      }
    }
  }

  void _onChanged(String text) {
    widget.onChangeValue(text);
    _debounce?.cancel();
    if (text.length < 3) {
      setState(() {
        _suggestions = [];
        _showSuggestions = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      setState(() => _loading = true);
      try {
        final results = await searchLocation(text);
        if (!mounted) return;
        setState(() {
          _suggestions = results;
          _showSuggestions = results.isNotEmpty;
        });
      } catch (e) {
        debugPrint('Search error: $e');
      } finally {
        if (mounted) setState(() => _loading = false);
      }
    });
  }

  void _select(LocationResult item) {
    widget.onSelect(item);
    widget.onChangeValue(item.displayName);
    _focus.unfocus();
    setState(() {
      _showSuggestions = false;
      _suggestions = [];
    });
  }

  void _clear() {
    widget.onChangeValue('');
    setState(() {
      _suggestions = [];
      _showSuggestions = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 44,
          child: Row(
            children: [
              const SizedBox(width: 14),
              Icon(Icons.circle, size: 10, color: widget.iconColor),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  onChanged: _onChanged,
                  style: TextStyle(fontSize: 16, color: p.text),
                  decoration: InputDecoration(
                    hintText: widget.placeholder,
                    hintStyle: TextStyle(color: p.dark ? kGrey : const Color(0xFFC7C7CC)),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.only(right: 14),
                  child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else if (widget.value.isNotEmpty)
                IconButton(
                  onPressed: _clear,
                  icon: const Icon(Icons.cancel, size: 18, color: Color(0xFFC7C7CC)),
                )
              else if (widget.onUseCurrentLocation != null)
                IconButton(
                  tooltip: 'Use current location',
                  onPressed: widget.onUseCurrentLocation,
                  icon: const Icon(Icons.my_location, size: 18, color: kBlue),
                )
              else
                const SizedBox(width: 14),
            ],
          ),
        ),
        if (_showSuggestions)
          Container(
            constraints: const BoxConstraints(maxHeight: 200),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: _suggestions.length,
              separatorBuilder: (_, _) => Divider(height: 1, color: p.border),
              itemBuilder: (context, i) {
                final item = _suggestions[i];
                return InkWell(
                  onTap: () => _select(item),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          margin: const EdgeInsets.only(right: 10),
                          decoration: BoxDecoration(
                            color: kBlue.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: const Icon(Icons.location_on, size: 14, color: kBlue),
                        ),
                        Expanded(
                          child: Text(item.displayName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14, color: p.dark ? const Color(0xFFE5E5EA) : p.text)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
