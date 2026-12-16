import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../domain/catalog.dart';
import '../../domain/cruise_import.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../common/fields.dart';
import '../common/format.dart';
import '../common/widgets.dart';

/// Imports a forester's cruise from a CSV file.
class CruiseImportScreen extends StatefulWidget {
  const CruiseImportScreen({super.key, required this.bundle, this.initialFile});

  final SaleBundle bundle;

  /// A file name and its contents, to skip the file picker (tests).
  final (String, String)? initialFile;

  @override
  State<CruiseImportScreen> createState() => _CruiseImportScreenState();
}

class _CruiseImportScreenState extends State<CruiseImportScreen> {
  String? _fileName;
  CruiseImportResult? _result;
  String? _error;
  bool _replace = true;
  PlotType _plotType = PlotType.fixedRadius;
  double _factor = 0.2;
  String? _standId;

  @override
  void initState() {
    super.initState();
    if (widget.initialFile != null) _parse(widget.initialFile!);
    _standId = widget.bundle.stands.length == 1 ? widget.bundle.stands.single.id : null;
  }

  void _parse((String, String) file) {
    setState(() {
      _fileName = file.$1;
      try {
        _result = CruiseImporter(defaultRule: widget.bundle.sale.logRule.unit).parse(file.$2);
        _error = null;
      } on CruiseImportException catch (e) {
        _result = null;
        _error = e.message;
      }
    });
  }

  Future<void> _pick() async {
    final file = await context.read<AppServices>().device.pickTextFile();
    if (file != null) _parse(file);
  }

  Future<void> _import() async {
    final r = _result!;
    final saleId = widget.bundle.sale.id;
    final state = context.read<AppState>();
    if (r.kind == CruiseFileKind.summary) {
      final standsByName = {for (final s in widget.bundle.stands) s.name.toLowerCase(): s.id};
      final lines = [
        if (!_replace) ...widget.bundle.cruiseLines,
        for (final l in r.lines)
          CruiseLine(
            id: newId(),
            saleId: saleId,
            standId: l.standName == null ? null : standsByName[l.standName!.toLowerCase()],
            product: l.product,
            volume: l.volume,
            unit: l.unit,
            trees: l.trees,
            source: 'import',
            note: _fileName ?? '',
          ),
      ];
      await state.update(saleId, (repo) => repo.replaceCruiseLines(saleId, lines));
    } else {
      final byPlot = <int, List<ImportedTree>>{};
      for (final t in r.trees) {
        byPlot.putIfAbsent(t.plot, () => []).add(t);
      }
      final used = widget.bundle.plots.map((p) => p.number).toSet();
      var next = Repository.nextPlotNumber(widget.bundle.plots);
      await state.update(saleId, (repo) async {
        for (final e in byPlot.entries) {
          final number = used.contains(e.key) ? next++ : e.key;
          final id = newId();
          await repo.savePlot(
            Plot(
              id: id,
              saleId: saleId,
              standId: _standId,
              number: number,
              type: _plotType,
              factor: _factor,
              recordedAt: DateTime.now(),
              notes: 'Imported from ${_fileName ?? 'file'}',
              trees: [
                for (final t in e.value)
                  PlotTree(id: newId(), plotId: id, product: t.product, dbh: t.dbh, logs: t.logs, count: t.count),
              ],
            ),
          );
        }
      });
    }
    if (mounted) {
      toast(
        context,
        r.kind == CruiseFileKind.summary
            ? 'Imported ${Fmt.plural(r.lines.length, 'cruise line')}.'
            : 'Imported ${Fmt.plural(r.plotCount, 'plot')}.',
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('Import a cruise')),
      bottomNavigationBar: r == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: _import,
                  icon: const Icon(Icons.download_done),
                  label: Text(
                    r.kind == CruiseFileKind.summary
                        ? 'Import ${Fmt.plural(r.lines.length, 'line')}'
                        : 'Import ${Fmt.plural(r.plotCount, 'plot')}',
                  ),
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionCard(
            title: _fileName ?? 'Choose a CSV file',
            icon: Icons.upload_file_outlined,
            subtitle: _fileName == null
                ? 'Export the cruise from your forester\'s spreadsheet or cruise program as CSV.'
                : null,
            child: Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _pick,
                icon: const Icon(Icons.folder_open),
                label: Text(_fileName == null ? 'Choose file' : 'Choose another file'),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Callout(tone: Tone.problem, icon: Icons.error_outline, title: 'Could not import', text: _error!),
          if (r == null && _error == null) const _FormatHelp(),
          if (r != null) ...[
            if (r.warnings.isNotEmpty) ...[
              Callout(
                tone: Tone.warning,
                icon: Icons.warning_amber_rounded,
                title: Fmt.plural(r.warnings.length, 'note'),
                text: r.warnings.take(8).join('\n') + (r.warnings.length > 8 ? '\n…' : ''),
              ),
              const SizedBox(height: 12),
            ],
            if (r.kind == CruiseFileKind.summary)
              SectionCard(
                title: 'Volumes by product',
                icon: Icons.table_rows_outlined,
                child: Column(
                  children: [
                    for (final l in r.lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(child: Text(l.product.label)),
                            Text(Fmt.volume(l.volume, l.unit), style: theme.textTheme.labelLarge),
                          ],
                        ),
                      ),
                    if (widget.bundle.cruiseLines.isNotEmpty) ...[
                      const Divider(),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _replace,
                        onChanged: (v) => setState(() => _replace = v),
                        title: const Text('Replace the current cruise'),
                        subtitle: Text('${Fmt.plural(widget.bundle.cruiseLines.length, 'line')} now'),
                      ),
                    ],
                  ],
                ),
              )
            else
              SectionCard(
                title: '${Fmt.plural(r.trees.length, 'tree')} on ${Fmt.plural(r.plotCount, 'plot')}',
                icon: Icons.park_outlined,
                subtitle: 'How were these plots laid out?',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<PlotType>(
                      segments: const [
                        ButtonSegment(value: PlotType.fixedRadius, label: Text('Fixed radius')),
                        ButtonSegment(value: PlotType.prism, label: Text('Prism')),
                      ],
                      selected: {_plotType},
                      onSelectionChanged: (s) => setState(() {
                        _plotType = s.first;
                        _factor = _plotType == PlotType.prism ? 10 : 0.2;
                      }),
                    ),
                    const SizedBox(height: 12),
                    NumberField(
                      label: _plotType == PlotType.prism ? 'Basal area factor' : 'Plot size',
                      suffix: _plotType == PlotType.prism ? null : 'acre',
                      value: _factor,
                      onChanged: (v) => setState(() => _factor = v ?? _factor),
                    ),
                    if (widget.bundle.stands.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String?>(
                        initialValue: _standId,
                        decoration: const InputDecoration(labelText: 'Stand'),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('Not assigned')),
                          for (final s in widget.bundle.stands) DropdownMenuItem(value: s.id, child: Text(s.name)),
                        ],
                        onChanged: (v) => setState(() => _standId = v),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _FormatHelp extends StatelessWidget {
  const _FormatHelp();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mono = theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace', height: 1.5);
    return SectionCard(
      title: 'What the file can look like',
      icon: Icons.help_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('A volume summary, one row per product:', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 6),
          Text(
            'Species,Product,Volume,Unit\nRed oak,Sawtimber,42.6,MBF Doyle\nMixed hardwood,Pulpwood,380,tons',
            style: mono,
          ),
          const SizedBox(height: 12),
          Text('Or a tree tally, one row per tree:', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 6),
          Text('Plot,Species,DBH,Logs\n1,White oak,18,2.5\n1,Red maple,11,2', style: mono),
          const SizedBox(height: 12),
          Text(
            'Column names can vary ("Spp", "Qty", "Tons", "Height ft"). Title rows above the header are skipped.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Adds or edits one cruise line by hand.
class CruiseLineSheet extends StatefulWidget {
  const CruiseLineSheet({super.key, required this.saleId, this.line, required this.defaultUnit});

  final String saleId;
  final CruiseLine? line;
  final VolumeUnit defaultUnit;

  @override
  State<CruiseLineSheet> createState() => _CruiseLineSheetState();
}

class _CruiseLineSheetState extends State<CruiseLineSheet> {
  late Product _product = widget.line?.product ?? const Product('red_oak', ProductClass.sawtimber);
  late double? _volume = widget.line?.volume;
  late VolumeUnit _unit = widget.line?.unit ?? widget.defaultUnit;
  late double? _trees = widget.line?.trees?.toDouble();

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.line == null ? 'Add a cruise line' : 'Edit cruise line',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 14),
          ProductPicker(value: _product, onChanged: (p) => setState(() => _product = p)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: NumberField(label: 'Volume', value: _volume, onChanged: (v) => setState(() => _volume = v)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: UnitDropdown(value: _unit, onChanged: (u) => setState(() => _unit = u)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          NumberField(
            label: 'Trees (optional)',
            value: _trees,
            decimal: false,
            onChanged: (v) => setState(() => _trees = v),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (widget.line != null)
                TextButton(
                  onPressed: () async {
                    await state.update(widget.saleId, (r) => r.deleteCruiseLine(widget.line!));
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: const Text('Delete'),
                ),
              const Spacer(),
              FilledButton(
                onPressed: _volume == null || _volume! <= 0
                    ? null
                    : () async {
                        final line = CruiseLine(
                          id: widget.line?.id ?? newId(),
                          saleId: widget.saleId,
                          standId: widget.line?.standId,
                          product: _product,
                          volume: _volume!,
                          unit: _unit,
                          trees: _trees?.round(),
                          source: widget.line?.source ?? 'manual',
                          note: widget.line?.note ?? '',
                        );
                        await state.update(widget.saleId, (r) => r.saveCruiseLine(line));
                        if (context.mounted) Navigator.pop(context);
                      },
                child: const Text('Save'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
