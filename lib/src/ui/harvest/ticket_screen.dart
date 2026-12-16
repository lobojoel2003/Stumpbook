import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../domain/catalog.dart';
import '../../domain/harvest_check.dart';
import '../../domain/models.dart';
import '../../domain/ticket_parser.dart';
import '../../state/app_state.dart';
import '../common/fields.dart';
import '../common/format.dart';
import '../common/widgets.dart';

/// Adds or edits a load. When it comes from a photo, the fields Stumpbook
/// read are marked so the owner checks them against the ticket.
class TicketScreen extends StatefulWidget {
  const TicketScreen({super.key, required this.bundle, this.ticket, this.photoPath, this.ocrText, this.draft});

  final SaleBundle bundle;
  final ScaleTicket? ticket;
  final String? photoPath;
  final String? ocrText;
  final TicketDraft? draft;

  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  late ScaleTicket _t = widget.ticket ?? _initial();
  late final Set<String> _read = {...?widget.draft?.found};
  bool _saving = false;

  SaleBundle get _b => widget.bundle;

  /// A new ticket, pre-filled from the photo and from the last load.
  ScaleTicket _initial() {
    final d = widget.draft;
    final last = _b.tickets.isEmpty ? null : _b.tickets.first;
    final contract = _b.contract;
    var product =
        last?.product ??
        (contract?.products.isNotEmpty == true ? contract!.products.first.product : null) ??
        (_b.cruise.products.isNotEmpty
            ? _b.cruise.products.first.product
            : const Product('pine', ProductClass.pulpwood));
    if (d?.species != null || d?.productClass != null) {
      product = Product(d?.species?.code ?? product.speciesCode, d?.productClass ?? product.productClass);
    }
    final unit = d?.unit ?? contract?.productFor(product)?.unit ?? last?.unit ?? VolumeUnit.ton;
    return ScaleTicket(
      id: newId(),
      saleId: _b.sale.id,
      loadTicketNo: d?.loadTicketNo ?? _nextLoadNumber(),
      millTicketNo: d?.millTicketNo ?? '',
      date: d?.date ?? DateTime.now(),
      mill: d?.mill ?? last?.mill ?? '',
      truck: d?.truck ?? '',
      product: product,
      grossLbs: d?.grossLbs,
      tareLbs: d?.tareLbs,
      netLbs: d?.netLbs,
      volume: d?.volume,
      unit: unit,
      rate: d?.rate,
      amount: d?.amount,
      photoPath: widget.photoPath,
      ocrText: widget.ocrText,
      entryMode: widget.photoPath == null ? EntryMode.manual : EntryMode.scan,
      createdAt: DateTime.now(),
    );
  }

  String _nextLoadNumber() {
    var best = -1;
    String prefix = '';
    for (final t in _b.tickets) {
      final s = HarvestChecker.splitTicketNumber(t.loadTicketNo);
      if (s != null && s.$2 > best) {
        best = s.$2;
        prefix = s.$1;
      }
    }
    if (best < 0) return _b.contract?.ticketBookFrom ?? '';
    return '$prefix${best + 1}';
  }

  ScaleTicket _copy({
    String? loadTicketNo,
    String? millTicketNo,
    DateTime? date,
    String? mill,
    String? truck,
    Product? product,
    double? Function()? grossLbs,
    double? Function()? tareLbs,
    double? Function()? netLbs,
    double? Function()? volume,
    VolumeUnit? unit,
    double? Function()? rate,
    double? Function()? amount,
    String? note,
  }) => ScaleTicket(
    id: _t.id,
    saleId: _t.saleId,
    loadTicketNo: loadTicketNo ?? _t.loadTicketNo,
    millTicketNo: millTicketNo ?? _t.millTicketNo,
    date: date ?? _t.date,
    mill: mill ?? _t.mill,
    truck: truck ?? _t.truck,
    product: product ?? _t.product,
    grossLbs: grossLbs == null ? _t.grossLbs : grossLbs(),
    tareLbs: tareLbs == null ? _t.tareLbs : tareLbs(),
    netLbs: netLbs == null ? _t.netLbs : netLbs(),
    volume: volume == null ? _t.volume : volume(),
    unit: unit ?? _t.unit,
    rate: rate == null ? _t.rate : rate(),
    amount: amount == null ? _t.amount : amount(),
    photoPath: _t.photoPath,
    ocrText: _t.ocrText,
    entryMode: _t.entryMode,
    note: note ?? _t.note,
    createdAt: _t.createdAt,
  );

  void _edit(ScaleTicket t, [String? field]) => setState(() {
    _t = t;
    if (field != null) _read.remove(field);
  });

  /// The checks for this ticket, as if it were saved now.
  List<TicketFlag> _checks() {
    final others = [
      for (final t in _b.tickets)
        if (t.id != _t.id) t,
    ];
    final report = HarvestChecker.check(
      tickets: [...others, _t],
      contract: _b.contract,
      cruise: _b.cruise,
      payments: _b.payments,
      acks: _b.acks,
      today: _b.asOf,
    );
    return report.flagsByTicket[_t.id] ?? const [];
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final t = _t;
    await context.read<AppState>().update(t.saleId, (r) => r.saveTicket(t));
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    final ok = await confirm(
      context,
      title: 'Delete ${_t.displayNumber}?',
      message: 'The load and its photo are removed.',
    );
    if (!ok || !mounted) return;
    final services = context.read<AppServices>();
    await context.read<AppState>().update(_t.saleId, (r) => r.deleteTicket(_t));
    await services.device.deletePhoto(_t.photoPath);
    if (mounted) Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final checks = _checks();
    final cp = _b.contract?.productFor(_t.product);
    final vol = _t.effectiveVolume;
    final scanned = widget.draft != null;
    final net = _t.effectiveNetLbs;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.ticket == null ? 'New load' : _t.displayNumber),
        actions: [
          if (widget.ticket != null)
            IconButton(tooltip: 'Delete load', icon: const Icon(Icons.delete_outline), onPressed: _delete),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(onPressed: _saving ? null : _save, child: const Text('Save')),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          if (_t.photoPath != null) ...[_Photo(path: _t.photoPath!), const SizedBox(height: 12)],
          if (scanned)
            Callout(
              tone: widget.draft!.isEmpty ? Tone.warning : Tone.info,
              icon: Icons.auto_awesome,
              title: widget.draft!.isEmpty
                  ? 'Nothing could be read'
                  : 'Read ${Fmt.plural(widget.draft!.found.length, 'field')} from the photo',
              text: widget.draft!.isEmpty
                  ? 'Type the ticket in below. The photo is saved with the load.'
                  : 'Check each field with the sparkle icon against the ticket before saving.',
            ),
          const SizedBox(height: 12),
          _Section(
            title: 'Ticket',
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextValueField(
                      fieldKey: const Key('load-ticket'),
                      label: 'Load ticket #',
                      value: _t.loadTicketNo,
                      highlight: _read.contains('loadTicketNo'),
                      capitalization: TextCapitalization.characters,
                      onChanged: (v) => _edit(_copy(loadTicketNo: v.trim()), 'loadTicketNo'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextValueField(
                      label: 'Mill ticket #',
                      value: _t.millTicketNo,
                      highlight: _read.contains('millTicketNo'),
                      capitalization: TextCapitalization.characters,
                      onChanged: (v) => _edit(_copy(millTicketNo: v.trim()), 'millTicketNo'),
                    ),
                  ),
                ],
              ),
              DateField(
                label: 'Date',
                value: _t.date,
                allowClear: false,
                highlight: _read.contains('date'),
                onChanged: (d) => _edit(_copy(date: d), 'date'),
              ),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextValueField(
                      label: 'Mill',
                      value: _t.mill,
                      highlight: _read.contains('mill'),
                      capitalization: TextCapitalization.words,
                      onChanged: (v) => _edit(_copy(mill: v), 'mill'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextValueField(
                      label: 'Truck',
                      value: _t.truck,
                      highlight: _read.contains('truck'),
                      capitalization: TextCapitalization.characters,
                      onChanged: (v) => _edit(_copy(truck: v), 'truck'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          _Section(
            title: 'Product',
            children: [
              ProductPicker(
                value: _t.product,
                highlight: _read.contains('species') || _read.contains('productClass'),
                onChanged: (p) {
                  final contractUnit = _b.contract?.productFor(p)?.unit;
                  _edit(_copy(product: p, unit: contractUnit), 'species');
                  _read.remove('productClass');
                },
              ),
            ],
          ),
          _Section(
            title: 'Scale',
            children: [
              UnitDropdown(
                label: 'Measured in',
                value: _t.unit,
                highlight: _read.contains('volume') && widget.draft?.unit != null,
                onChanged: (u) => _edit(_copy(unit: u)),
              ),
              if (_t.unit == VolumeUnit.ton) ...[
                Row(
                  children: [
                    Expanded(
                      child: NumberField(
                        label: 'Gross',
                        suffix: 'lb',
                        value: _t.grossLbs,
                        highlight: _read.contains('grossLbs'),
                        onChanged: (v) => _edit(_copy(grossLbs: () => v), 'grossLbs'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: NumberField(
                        label: 'Tare',
                        suffix: 'lb',
                        value: _t.tareLbs,
                        highlight: _read.contains('tareLbs'),
                        onChanged: (v) => _edit(_copy(tareLbs: () => v), 'tareLbs'),
                      ),
                    ),
                  ],
                ),
                NumberField(
                  label: 'Net',
                  suffix: 'lb',
                  value: _t.netLbs,
                  highlight: _read.contains('netLbs'),
                  helper: _t.netLbs == null && net != null ? 'Gross − tare = ${Fmt.number(net, digits: 0)} lb' : null,
                  onChanged: (v) => _edit(_copy(netLbs: () => v), 'netLbs'),
                ),
              ],
              NumberField(
                fieldKey: const Key('volume'),
                label: _t.unit == VolumeUnit.ton ? 'Net tons' : 'Volume',
                suffix: _t.unit.label,
                value: _t.volume,
                highlight: _read.contains('volume'),
                helper: _t.volume == null && vol != null ? '${Fmt.number(vol)} from the net weight' : null,
                onChanged: (v) => _edit(_copy(volume: () => v), 'volume'),
              ),
            ],
          ),
          _Section(
            title: 'Stumpage',
            children: [
              Row(
                children: [
                  Expanded(
                    child: NumberField(
                      fieldKey: const Key('rate'),
                      label: 'Rate paid',
                      prefix: '\$',
                      suffix: '/${_t.unit.short}',
                      value: _t.rate,
                      highlight: _read.contains('rate'),
                      onChanged: (v) => _edit(_copy(rate: () => v), 'rate'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: NumberField(
                      label: 'Amount paid',
                      prefix: '\$',
                      value: _t.amount,
                      highlight: _read.contains('amount'),
                      onChanged: (v) => _edit(_copy(amount: () => v), 'amount'),
                    ),
                  ),
                ],
              ),
              if (cp != null)
                Text(
                  'Contract: ${Fmt.rate(cp.price, cp.unit)}'
                  '${vol != null && cp.unit == _t.unit ? ' → ${Fmt.money(vol * cp.price)} for this load' : ''}',
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
          _Section(
            title: 'Checks',
            children: [
              if (checks.isEmpty)
                const Callout(tone: Tone.ok, icon: Icons.verified_outlined, text: 'No problems found with this load.')
              else
                for (final f in checks)
                  Callout(
                    tone: severityTone(f.severity),
                    icon: severityIcon(f.severity),
                    title: f.title,
                    text: f.detail,
                  ),
            ],
          ),
          _Section(
            title: 'Note',
            children: [
              TextValueField(
                label: 'Note',
                value: _t.note,
                maxLines: 3,
                onChanged: (v) => _edit(_copy(note: v)),
              ),
              if (_t.ocrText != null && _t.ocrText!.isNotEmpty)
                Theme(
                  data: theme.copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text('Text read from the photo', style: theme.textTheme.titleSmall),
                    children: [
                      SelectableText(_t.ocrText!, style: theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace')),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.path});
  final String path;

  @override
  Widget build(BuildContext context) {
    final file = File(path);
    if (!file.existsSync()) {
      return const Callout(
        tone: Tone.warning,
        icon: Icons.image_not_supported_outlined,
        text: 'The photo for this ticket is no longer on this phone.',
      );
    }
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
            body: InteractiveViewer(maxScale: 6, child: Center(child: Image.file(file))),
          ),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: 200,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.file(file, fit: BoxFit.cover),
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.zoom_in, color: Colors.white, size: 16),
                      SizedBox(width: 4),
                      Text('Tap to zoom', style: TextStyle(color: Colors.white, fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
