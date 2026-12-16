import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../domain/catalog.dart';
import '../../domain/cruise.dart';
import '../../domain/models.dart';
import '../../domain/volume.dart';
import '../../services/device_services.dart';
import '../../state/app_state.dart';
import '../common/fields.dart';
import '../common/format.dart';
import '../common/widgets.dart';

String _inches(double v) => '${Fmt.number(v, digits: 1).replaceFirst(RegExp(r'\.0$'), '')}″';

String _logsLabel(double v) {
  final whole = v.floor();
  final half = v - whole >= 0.5;
  final text = whole == 0 ? (half ? '½' : '0') : '$whole${half ? '½' : ''}';
  return '$text ${v == 1 ? 'log' : 'logs'}';
}

/// Records one sample plot: where it is, how it was laid out, and the trees.
class PlotScreen extends StatefulWidget {
  const PlotScreen({super.key, required this.bundle, this.plot});

  final SaleBundle bundle;
  final Plot? plot;

  @override
  State<PlotScreen> createState() => _PlotScreenState();
}

class _PlotScreenState extends State<PlotScreen> {
  late Plot _plot =
      widget.plot ??
      Plot(
        id: newId(),
        saleId: widget.bundle.sale.id,
        standId: widget.bundle.stands.length == 1 ? widget.bundle.stands.single.id : null,
        number: Repository.nextPlotNumber(widget.bundle.plots),
        type: widget.bundle.plots.isEmpty ? PlotType.fixedRadius : widget.bundle.plots.last.type,
        factor: widget.bundle.plots.isEmpty ? 0.2 : widget.bundle.plots.last.factor,
        recordedAt: DateTime.now(),
      );
  bool _locating = false;
  bool _dirty = false;

  LogRule get _rule => widget.bundle.sale.logRule;

  void _set(Plot p) => setState(() {
    _plot = p;
    _dirty = true;
  });

  Future<void> _save() async {
    await context.read<AppState>().update(_plot.saleId, (r) => r.savePlot(_plot));
    if (mounted) Navigator.pop(context);
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      final p = await context.read<AppServices>().device.currentLocation();
      _set(_plot.copyWith(location: p));
    } on DeviceException catch (e) {
      if (mounted) toast(context, e.message);
    } catch (e) {
      if (mounted) toast(context, 'Could not get your location ($e).');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _editTree([PlotTree? tree]) async {
    final recent = <String>{
      for (final t in [..._plot.trees.reversed, for (final p in widget.bundle.plots.reversed) ...p.trees])
        t.product.speciesCode,
    }.take(6).toList();
    final result = await showModalBottomSheet<_TreeResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TreeSheet(
        plotId: _plot.id,
        tree: tree ?? (_plot.trees.isEmpty ? null : _plot.trees.last),
        editing: tree != null,
        recentSpecies: recent,
        rule: _rule,
      ),
    );
    if (result == null) return;
    final trees = [..._plot.trees];
    if (result.delete) {
      trees.removeWhere((t) => t.id == tree?.id);
    } else if (tree != null) {
      trees[trees.indexWhere((t) => t.id == tree.id)] = result.tree!;
    } else {
      trees.add(result.tree!);
    }
    _set(_plot.copyWith(trees: trees));
    if (result.again && mounted) await _editTree();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final perAcre = PlotCruise.plotPerAcre(_plot, _rule);
    var tpa = 0.0;
    var ba = 0.0;
    for (final t in _plot.trees) {
      final f = PlotCruise.treesPerAcreFactor(_plot, t.dbh) * t.count;
      tpa += f;
      ba += f * TreeVolume.basalArea(t.dbh);
    }
    final factors = _plot.type == PlotType.fixedRadius
        ? const [(0.05, '1/20 ac'), (0.1, '1/10 ac'), (0.2, '1/5 ac'), (0.25, '1/4 ac')]
        : const [(5.0, 'BAF 5'), (10.0, 'BAF 10'), (20.0, 'BAF 20'), (40.0, 'BAF 40')];

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await confirm(
          context,
          title: 'Discard this plot?',
          message: 'Your changes have not been saved.',
          action: 'Discard',
        );
        if (discard && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Plot ${_plot.number}'),
          actions: [
            if (widget.plot != null)
              IconButton(
                tooltip: 'Delete plot',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final ok = await confirm(
                    context,
                    title: 'Delete plot ${_plot.number}?',
                    message: 'Its trees are removed from your estimate.',
                  );
                  if (!ok || !context.mounted) return;
                  await context.read<AppState>().update(_plot.saleId, (r) => r.deletePlot(_plot));
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(onPressed: _save, child: const Text('Save')),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _editTree,
          icon: const Icon(Icons.add),
          label: const Text('Add tree'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            SectionCard(
              title: 'Layout',
              icon: Icons.adjust,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<PlotType>(
                    segments: const [
                      ButtonSegment(value: PlotType.fixedRadius, label: Text('Fixed radius')),
                      ButtonSegment(value: PlotType.prism, label: Text('Prism')),
                    ],
                    selected: {_plot.type},
                    onSelectionChanged: (s) =>
                        _set(_plot.copyWith(type: s.first, factor: s.first == PlotType.prism ? 10 : 0.2)),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final (value, label) in factors)
                        ChoiceChip(
                          label: Text(label),
                          selected: (_plot.factor - value).abs() < 1e-9,
                          onSelected: (_) => _set(_plot.copyWith(factor: value)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _plot.type == PlotType.fixedRadius
                        ? 'Tally every tree whose center is within ${_radiusFeet(_plot.factor).toStringAsFixed(1)} ft of plot center.'
                        : 'Tally every tree that appears "in" through the prism, turning a full circle at plot center.',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (widget.bundle.stands.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String?>(
                      initialValue: widget.bundle.stands.any((s) => s.id == _plot.standId) ? _plot.standId : null,
                      decoration: const InputDecoration(labelText: 'Stand'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Not assigned')),
                        for (final s in widget.bundle.stands) DropdownMenuItem(value: s.id, child: Text(s.name)),
                      ],
                      onChanged: (v) => _set(_plot.copyWith(standId: v)),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.place_outlined, size: 18, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _plot.location == null ? 'No location recorded' : _plot.location.toString(),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _locating ? null : _locate,
                        icon: _locating
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.my_location, size: 18),
                        label: Text(_plot.location == null ? 'Record GPS' : 'Update'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Trees',
              icon: Icons.park_outlined,
              trailing: Text(
                Fmt.plural(_plot.trees.fold(0, (a, t) => a + t.count), 'tree'),
                style: theme.textTheme.labelLarge,
              ),
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
              child: _plot.trees.isEmpty
                  ? const EmptyHint(
                      icon: Icons.park_outlined,
                      title: 'No trees yet',
                      message: 'Add each tree on the plot with its diameter at breast height and the number of 16-foot logs.',
                    )
                  : Column(
                      children: [
                        for (final t in _plot.trees)
                          ListTile(
                            contentPadding: const EdgeInsets.only(left: 0, right: 8),
                            title: Text(t.product.species.name),
                            subtitle: Text(
                              '${t.product.productClass.label} · ${_inches(t.dbh)} · ${_logsLabel(t.logs)}',
                            ),
                            trailing: t.count > 1 ? Pill('×${t.count}', tone: Tone.ok) : null,
                            onTap: () => _editTree(t),
                          ),
                      ],
                    ),
            ),
            if (_plot.trees.isNotEmpty) ...[
              const SizedBox(height: 12),
              SectionCard(
                title: 'Per acre from this plot',
                icon: Icons.functions,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StatGrid(
                      children: [
                        StatTile(label: 'Trees per acre', value: Fmt.number(tpa, digits: 0)),
                        StatTile(label: 'Basal area', value: '${Fmt.number(ba, digits: 0)} ft²/ac'),
                      ],
                    ),
                    const SizedBox(height: 12),
                    for (final e in perAcre.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Expanded(child: Text(e.key.label)),
                            Text(
                              '${Fmt.volume(e.value, PlotCruise.unitFor(e.key.productClass, _rule))}/ac',
                              style: theme.textTheme.labelLarge,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Radius of a circular plot of [acres] (1 acre = 43,560 ft²).
  static double _radiusFeet(double acres) => math.sqrt(acres * 43560 / math.pi);
}

class _TreeResult {
  const _TreeResult({this.tree, this.delete = false, this.again = false});
  final PlotTree? tree;
  final bool delete;
  final bool again;
}

class _TreeSheet extends StatefulWidget {
  const _TreeSheet({
    required this.plotId,
    required this.tree,
    required this.editing,
    required this.recentSpecies,
    required this.rule,
  });

  final String plotId;
  final PlotTree? tree;
  final bool editing;
  final List<String> recentSpecies;
  final LogRule rule;

  @override
  State<_TreeSheet> createState() => _TreeSheetState();
}

class _TreeSheetState extends State<_TreeSheet> {
  late Product _product = widget.tree?.product ?? const Product('red_oak', ProductClass.sawtimber);
  late double _dbh = widget.tree?.dbh ?? 14;
  late double _logs = widget.tree?.logs ?? 2;
  late int _count = widget.editing ? widget.tree!.count : 1;
  late bool _classTouched = widget.editing;

  void _autoClass() {
    if (_classTouched) return;
    final saw = _product.species.woodType == WoodType.softwood ? _dbh >= 10 : _dbh >= 12;
    _product = Product(_product.speciesCode, saw ? ProductClass.sawtimber : ProductClass.pulpwood);
  }

  PlotTree _build() => PlotTree(
    id: widget.editing ? widget.tree!.id : newId(),
    plotId: widget.plotId,
    product: _product,
    dbh: _dbh,
    logs: _logs,
    count: _count,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = PlotCruise.unitFor(_product.productClass, widget.rule);
    final volume = PlotCruise.treeVolume(_build(), widget.rule);
    final chips = {...widget.recentSpecies, 'red_oak', 'white_oak', 'pine', 'yellow_poplar', 'hard_maple'}.take(8);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.editing ? 'Edit tree' : 'Add tree', style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 2,
              children: [
                for (final code in chips)
                  ChoiceChip(
                    label: Text(SpeciesCatalog.byCode(code).name),
                    selected: _product.speciesCode == code,
                    onSelected: (_) => setState(() {
                      _product = Product(code, _product.productClass);
                      _autoClass();
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ProductPicker(
              value: _product,
              onChanged: (p) => setState(() {
                if (p.productClass != _product.productClass) _classTouched = true;
                _product = p;
                _autoClass();
              }),
            ),
            const SizedBox(height: 12),
            CountStepper(
              label: 'DBH',
              value: _dbh,
              step: 1,
              min: 4,
              max: 60,
              format: _inches,
              onChanged: (v) => setState(() {
                _dbh = v;
                _autoClass();
              }),
            ),
            const SizedBox(height: 8),
            CountStepper(
              label: 'Merchantable height',
              value: _logs,
              step: 0.5,
              min: 0.5,
              max: 5,
              format: (v) => '${_logsLabel(v)} · ${(v * 16).round()} ft',
              onChanged: (v) => setState(() => _logs = v),
            ),
            const SizedBox(height: 8),
            CountStepper(
              label: 'How many like this',
              value: _count.toDouble(),
              step: 1,
              min: 1,
              max: 50,
              format: (v) => '${v.round()}',
              onChanged: (v) => setState(() => _count = v.round()),
            ),
            const SizedBox(height: 10),
            Text(
              'About ${unit.isBoardFeet ? '${Fmt.number(volume * 1000, digits: 0)} board feet ${widget.rule.label}' : '${Fmt.number(volume, digits: 2)} cords'} per tree.',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (widget.editing)
                  TextButton(
                    onPressed: () => Navigator.pop(context, const _TreeResult(delete: true)),
                    child: const Text('Remove'),
                  ),
                const Spacer(),
                if (!widget.editing)
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context, _TreeResult(tree: _build(), again: true)),
                    child: const Text('Add & next'),
                  ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => Navigator.pop(context, _TreeResult(tree: _build())),
                  child: Text(widget.editing ? 'Done' : 'Add'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
