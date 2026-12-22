import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../data/services/itinerary_transfer_service.dart';
import '../../../../domain/models/trip_itinerary.dart';

class ExportTripSheet extends StatefulWidget {
  const ExportTripSheet({
    super.key,
    required this.trip,
    this.transferService = const ItineraryTransferService(),
  });

  final TripItinerary trip;
  final ItineraryTransferService transferService;

  @override
  State<ExportTripSheet> createState() => _ExportTripSheetState();
}

class _ExportTripSheetState extends State<ExportTripSheet> {
  ExportFormat _format = ExportFormat.json;
  bool _savingFile = false;
  String? _savedPath;

  String get _payload => _format == ExportFormat.json
      ? widget.transferService.exportTripToJson(widget.trip)
      : widget.transferService.exportTripToGpx(widget.trip);

  Future<void> _copyToClipboard() async {
    await Clipboard.setData(ClipboardData(text: _payload));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Copied ${_format.name.toUpperCase()} itinerary to clipboard.',
        ),
      ),
    );
  }

  Future<void> _saveToFile() async {
    setState(() => _savingFile = true);
    try {
      final file = await widget.transferService.saveExportToFile(
        widget.trip,
        _format,
      );
      if (!mounted) return;
      setState(() => _savedPath = file.path);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved export: ${file.path}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save file: $e')),
      );
    } finally {
      if (mounted) setState(() => _savingFile = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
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
                color: theme.colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            'Export "${widget.trip.name}"',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'JSON preserves full TerraPlan details. GPX 1.1 opens in GPS & mapping apps.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          SegmentedButton<ExportFormat>(
            segments: const [
              ButtonSegment(
                value: ExportFormat.json,
                icon: Icon(Icons.data_object_rounded),
                label: Text('JSON'),
              ),
              ButtonSegment(
                value: ExportFormat.gpx,
                icon: Icon(Icons.route_rounded),
                label: Text('GPX 1.1'),
              ),
            ],
            selected: {_format},
            onSelectionChanged: (selected) {
              setState(() {
                _format = selected.first;
                _savedPath = null;
              });
            },
          ),
          const SizedBox(height: 12),
          Container(
            constraints: const BoxConstraints(maxHeight: 210),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                _payload,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
              ),
            ),
          ),
          if (_savedPath != null) ...[
            const SizedBox(height: 8),
            Text(
              'Saved to: $_savedPath',
              style: theme.textTheme.labelSmall?.copyWith(
                color: const Color(0xFF059669),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _copyToClipboard,
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copy'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _savingFile ? null : _saveToFile,
                  icon: _savingFile
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_alt_rounded),
                  label: const Text('Save File'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ImportTripSheet extends StatefulWidget {
  const ImportTripSheet({
    super.key,
    required this.onImportTrip,
    this.transferService = const ItineraryTransferService(),
  });

  final Future<void> Function(TripItinerary trip) onImportTrip;
  final ItineraryTransferService transferService;

  @override
  State<ImportTripSheet> createState() => _ImportTripSheetState();
}

class _ImportTripSheetState extends State<ImportTripSheet> {
  final TextEditingController _inputCtrl = TextEditingController();
  List<SavedExportFile> _savedFiles = const [];
  String? _error;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _loadSavedFiles();
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSavedFiles() async {
    final files = await widget.transferService.listSavedExports();
    if (mounted) setState(() => _savedFiles = files);
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.isNotEmpty) {
      setState(() {
        _inputCtrl.text = data.text!;
        _error = null;
      });
    }
  }

  Future<void> _loadFileIntoEditor(SavedExportFile file) async {
    try {
      final contents = await widget.transferService.readExportFile(file.path);
      if (mounted) {
        setState(() {
          _inputCtrl.text = contents;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Failed to read file: $e');
    }
  }

  Future<void> _importNow() async {
    setState(() {
      _error = null;
      _importing = true;
    });
    try {
      final trip = widget.transferService.importFromString(_inputCtrl.text);
      await widget.onImportTrip(trip);
      if (mounted) {
        Navigator.of(context).pop(trip);
      }
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Invalid JSON or GPX: $e');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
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
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Text(
                  'Import Trip (JSON / GPX)',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _pasteFromClipboard,
                  icon: const Icon(Icons.paste_rounded, size: 18),
                  label: const Text('Paste'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _inputCtrl,
              maxLines: 7,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: const InputDecoration(
                hintText: 'Paste TerraPlan JSON or GPX 1.1 XML here…',
                alignLabelWithHint: true,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.error, fontSize: 12.5),
              ),
            ],
            if (_savedFiles.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'Saved Exports On Device',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              ..._savedFiles.take(4).map(
                (file) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    file.format == ExportFormat.gpx
                        ? Icons.route_rounded
                        : Icons.data_object_rounded,
                    size: 20,
                  ),
                  title: Text(
                    file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${(file.sizeBytes / 1024).toStringAsFixed(1)} KB',
                  ),
                  trailing: TextButton(
                    onPressed: () => _loadFileIntoEditor(file),
                    child: const Text('Load'),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _importing ? null : _importNow,
              icon: _importing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.file_upload_rounded),
              label: const Text('Import Itinerary'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
