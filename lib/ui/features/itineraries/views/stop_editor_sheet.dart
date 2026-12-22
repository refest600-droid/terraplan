import 'package:flutter/material.dart';
import '../../../../domain/models/trip_itinerary.dart';

class StopEditorResult {
  const StopEditorResult({
    required this.tripId,
    required this.dayNumber,
    required this.title,
    required this.latitude,
    required this.longitude,
    required this.category,
    required this.timeLabel,
    required this.notes,
    required this.address,
  });

  final String tripId;
  final int dayNumber;
  final String title;
  final double latitude;
  final double longitude;
  final StopCategory category;
  final String timeLabel;
  final String notes;
  final String address;
}

class StopEditorSheet extends StatefulWidget {
  const StopEditorSheet({
    super.key,
    required this.trips,
    required this.initialTripId,
    required this.initialDayNumber,
    required this.initialLat,
    required this.initialLng,
    this.initialTitle = '',
    this.initialAddress = '',
    this.editingStop,
  });

  final List<TripItinerary> trips;
  final String initialTripId;
  final int initialDayNumber;
  final double initialLat;
  final double initialLng;
  final String initialTitle;
  final String initialAddress;
  final ItineraryStop? editingStop;

  @override
  State<StopEditorSheet> createState() => _StopEditorSheetState();
}

class _StopEditorSheetState extends State<StopEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late String _selectedTripId;
  late int _selectedDayNumber;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _timeCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  late StopCategory _category;

  TripItinerary get _selectedTrip => widget.trips.firstWhere(
    (t) => t.id == _selectedTripId,
    orElse: () => widget.trips.first,
  );

  @override
  void initState() {
    super.initState();
    final stop = widget.editingStop;
    _selectedTripId = widget.initialTripId;
    _selectedDayNumber = widget.initialDayNumber;
    _titleCtrl = TextEditingController(text: stop?.title ?? widget.initialTitle);
    _timeCtrl = TextEditingController(text: stop?.timeLabel ?? '');
    _notesCtrl = TextEditingController(text: stop?.notes ?? '');
    _addressCtrl = TextEditingController(
      text: stop?.address ?? widget.initialAddress,
    );
    _latCtrl = TextEditingController(
      text: (stop?.latitude ?? widget.initialLat).toStringAsFixed(5),
    );
    _lngCtrl = TextEditingController(
      text: (stop?.longitude ?? widget.initialLng).toStringAsFixed(5),
    );
    _category = stop?.category ?? StopCategory.sightseeing;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _timeCtrl.dispose();
    _notesCtrl.dispose();
    _addressCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final lat = double.tryParse(_latCtrl.text.trim()) ?? widget.initialLat;
    final lng = double.tryParse(_lngCtrl.text.trim()) ?? widget.initialLng;

    Navigator.of(context).pop(
      StopEditorResult(
        tripId: _selectedTripId,
        dayNumber: _selectedDayNumber,
        title: _titleCtrl.text.trim(),
        latitude: lat.clamp(-85.0, 85.0),
        longitude: lng.clamp(-180.0, 180.0),
        category: _category,
        timeLabel: _timeCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.editingStop != null;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                isEditing ? 'Edit Itinerary Stop' : 'Save Pin to Trip',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              if (!isEditing && widget.trips.length > 1) ...[
                DropdownButtonFormField<String>(
                  initialValue: _selectedTripId,
                  decoration: const InputDecoration(labelText: 'Trip'),
                  items: widget.trips
                      .map(
                        (t) => DropdownMenuItem(
                          value: t.id,
                          child: Text(t.name, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() {
                      _selectedTripId = val;
                      _selectedDayNumber = _selectedTrip.days.first.dayNumber;
                    });
                  },
                ),
                const SizedBox(height: 12),
              ],
              if (!isEditing) ...[
                DropdownButtonFormField<int>(
                  initialValue: _selectedDayNumber,
                  decoration: const InputDecoration(labelText: 'Day'),
                  items: _selectedTrip.days
                      .map(
                        (d) => DropdownMenuItem(
                          value: d.dayNumber,
                          child: Text(
                            d.title.isEmpty
                                ? 'Day ${d.dayNumber}'
                                : 'Day ${d.dayNumber} · ${d.title}',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedDayNumber = val);
                  },
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Place / Stop Title',
                  prefixIcon: Icon(Icons.pin_drop_rounded),
                ),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Please enter a stop name'
                    : null,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: StopCategory.values.map((cat) {
                  final selected = _category == cat;
                  return ChoiceChip(
                    selected: selected,
                    avatar: Icon(
                      cat.icon,
                      size: 16,
                      color: selected ? Colors.white : cat.color,
                    ),
                    label: Text(cat.label),
                    selectedColor: cat.color,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : null,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                    onSelected: (_) => setState(() => _category = cat),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _timeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Time (optional)',
                        hintText: 'e.g. 10:30',
                        prefixIcon: Icon(Icons.schedule_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _addressCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Area / Label',
                        hintText: 'District',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _latCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      decoration: const InputDecoration(labelText: 'Latitude'),
                      validator: (v) => double.tryParse(v ?? '') == null
                          ? 'Invalid'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _lngCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      decoration: const InputDecoration(labelText: 'Longitude'),
                      validator: (v) => double.tryParse(v ?? '') == null
                          ? 'Invalid'
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notes (tickets, tips, reservations)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _save,
                icon: Icon(isEditing ? Icons.check_rounded : Icons.bookmark_add_rounded),
                label: Text(isEditing ? 'Save Changes' : 'Add to Itinerary'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
