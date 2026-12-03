import 'package:flutter/material.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:iveco_find/src/core/theme/spaccing.dart';
import 'package:iveco_find/src/shared/models/location_model.dart';
import 'package:iveco_find/src/shared/models/section_model.dart';

/// Escolha do Setor onde o item foi encontrado (Localidade → Setor).
/// Devolve o id do Setor escolhido ou `null`.
Future<String?> showInventoryFoundSectionDialog(
  BuildContext context, {
  required String itemLabel,
  required Future<List<LocationModel>> Function() loadLocations,
  required Future<List<SectionModel>> Function(String locationId) loadSections,
  String? initialLocationId,
  String? initialSectionId,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => InventoryFoundSectionDialog(
      itemLabel: itemLabel,
      loadLocations: loadLocations,
      loadSections: loadSections,
      initialLocationId: initialLocationId,
      initialSectionId: initialSectionId,
    ),
  );
}

class InventoryFoundSectionDialog extends StatefulWidget {
  /// Código e nome do item, para lembrar o que está sendo marcado.
  final String itemLabel;
  final Future<List<LocationModel>> Function() loadLocations;
  final Future<List<SectionModel>> Function(String locationId) loadSections;
  final String? initialLocationId;
  final String? initialSectionId;

  const InventoryFoundSectionDialog({
    super.key,
    required this.itemLabel,
    required this.loadLocations,
    required this.loadSections,
    this.initialLocationId,
    this.initialSectionId,
  });

  @override
  State<InventoryFoundSectionDialog> createState() =>
      _InventoryFoundSectionDialogState();
}

class _InventoryFoundSectionDialogState
    extends State<InventoryFoundSectionDialog> {
  List<LocationModel> _locations = [];
  List<SectionModel> _sections = [];
  String? _locationId;
  String? _sectionId;
  bool _loadingLocations = true;
  bool _loadingSections = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final locations = await widget.loadLocations();
    if (!mounted) return;
    final initial = widget.initialLocationId;
    setState(() {
      _locations = locations;
      _loadingLocations = false;
    });
    if (initial != null && locations.any((l) => l.id == initial)) {
      await _selectLocation(initial, keepSection: widget.initialSectionId);
    }
  }

  Future<void> _selectLocation(String? id, {String? keepSection}) async {
    final request = ++_request;
    setState(() {
      _locationId = id;
      _sectionId = null;
      _sections = [];
      _loadingSections = id != null;
    });
    if (id == null) return;
    final sections = await widget.loadSections(id);
    if (!mounted || request != _request) return;
    setState(() {
      _sections = sections;
      _loadingSections = false;
      // Setor desativado não aparece na lista: aí a pessoa escolhe outro.
      if (keepSection != null && sections.any((s) => s.id == keepSection)) {
        _sectionId = keepSection;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l.inventoryFoundSectionTitle),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: md,
          children: [
            Text(widget.itemLabel),
            if (_loadingLocations)
              const Center(child: CircularProgressIndicator())
            else ...[
              DropdownButtonFormField<String>(
                key: const ValueKey('inventory-found-location'),
                initialValue: _locationId,
                isExpanded: true,
                decoration: InputDecoration(labelText: l.inventoryLocation),
                items: [
                  for (final loc in _locations)
                    DropdownMenuItem(value: loc.id, child: Text(loc.nome)),
                ],
                onChanged: (v) => _selectLocation(v),
              ),
              if (_loadingSections)
                const Center(child: CircularProgressIndicator())
              else
                DropdownButtonFormField<String>(
                  // Recria o campo ao trocar de Localidade (valor inicial novo).
                  key: ValueKey('inventory-found-section-$_locationId'),
                  initialValue: _sectionId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l.inventorySection),
                  items: [
                    for (final s in _sections)
                      DropdownMenuItem(value: s.id, child: Text(s.nome)),
                  ],
                  onChanged: _locationId == null
                      ? null
                      : (v) => setState(() => _sectionId = v),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.commonCancel),
        ),
        TextButton(
          key: const ValueKey('inventory-found-confirm'),
          onPressed: _sectionId == null
              ? null
              : () => Navigator.of(context).pop(_sectionId),
          child: Text(l.inventoryMarkFound),
        ),
      ],
    );
  }
}
