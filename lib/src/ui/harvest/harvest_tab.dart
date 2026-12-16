import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../domain/harvest_check.dart';
import '../../domain/models.dart';
import '../../domain/ticket_parser.dart';
import '../../state/app_state.dart';
import '../common/format.dart';
import '../common/widgets.dart';
import 'flag_sheet.dart';
import 'payment_sheet.dart';
import 'ticket_screen.dart';

/// The running tally, payments, problems and every load.
class HarvestTab extends StatelessWidget {
  const HarvestTab({super.key, required this.bundle});

  final SaleBundle bundle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = bundle;
    final r = b.report;
    final c = b.contract;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'scan-ticket',
        onPressed: () => addTicket(context, b),
        icon: const Icon(Icons.document_scanner_outlined),
        label: const Text('Add ticket'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          SectionCard(
            child: StatGrid(
              children: [
                StatTile(
                  icon: Icons.local_shipping_outlined,
                  label: 'Loads',
                  value: '${r.loads}',
                  caption: r.firstLoad == null
                      ? 'None yet'
                      : '${Fmt.dateShort(r.firstLoad!)} – ${Fmt.dateShort(r.lastLoad!)}',
                ),
                StatTile(
                  icon: Icons.payments_outlined,
                  label: c?.saleType == SaleType.lumpSum ? 'Lump sum' : 'Earned',
                  value: Fmt.money0(r.payments.earned),
                  caption: c == null ? 'As reported on tickets' : null,
                ),
                StatTile(
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Balance',
                  value: Fmt.money0(r.payments.balance),
                  color: r.payments.overdue > 1 ? toneColor(context, Tone.problem) : null,
                  caption: r.payments.overdue > 1
                      ? '${Fmt.money0(r.payments.overdue)} past due'
                      : '${Fmt.money0(r.payments.received)} received',
                ),
              ],
            ),
          ),
          if (c == null) ...[
            const SizedBox(height: 12),
            const Callout(
              tone: Tone.warning,
              icon: Icons.description_outlined,
              text:
                  'Enter the contract on the Sell tab so loads are checked against your prices, dates and ticket book.',
            ),
          ],
          const SizedBox(height: 20),
          if (b.tickets.isNotEmpty) ...[
            Row(
              children: [
                Text('Checks', style: theme.textTheme.titleLarge),
                const SizedBox(width: 8),
                if (r.flags.isNotEmpty)
                  Pill('${r.flags.length} open', tone: r.problemCount > 0 ? Tone.problem : Tone.warning),
              ],
            ),
            const SizedBox(height: 8),
            if (r.flags.isEmpty)
              const Callout(
                tone: Tone.ok,
                icon: Icons.verified_outlined,
                title: 'Every load checks out',
                text: 'Ticket numbers are in sequence and prices, weights and payments match the contract.',
              )
            else
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [for (final f in r.flags) _FlagTile(bundle: b, flag: f)],
                ),
              ),
            if (r.acknowledged.isNotEmpty)
              Theme(
                data: theme.copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(Fmt.plural(r.acknowledged.length, 'explained item'), style: theme.textTheme.titleSmall),
                  children: [
                    Card(
                      child: Column(
                        children: [for (final f in r.acknowledged) _FlagTile(bundle: b, flag: f, acknowledged: true)],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
          ],
          SectionCard(
            title: 'Harvested against the cruise',
            icon: Icons.stacked_bar_chart,
            child: r.tally.isEmpty
                ? const Text('No cruise or loads yet.')
                : Column(
                    children: [
                      for (final t in r.tally)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: ProgressRow(
                            label: t.product.label,
                            fraction: t.fractionOfCruise,
                            over: (t.fractionOfCruise ?? 0) > 1 + HarvestChecker.overCruiseTolerance,
                            trailing: t.cruise == null
                                ? Fmt.volume(t.harvested, t.unit)
                                : '${Fmt.number(t.harvested, digits: t.unit.isBoardFeet ? 1 : 0)} of ${Fmt.volume(t.cruise!, t.unit)}',
                            caption: [
                              Fmt.plural(t.loads, 'load'),
                              if (t.value > 0) Fmt.money0(t.value),
                              if (t.contractPrice != null) 'at ${Fmt.rate(t.contractPrice!, t.unit)}',
                              if (t.cruiseConverted) 'cruise converted',
                            ].join(' · '),
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Payments received',
            icon: Icons.payments_outlined,
            trailing: TextButton.icon(
              onPressed: () => openPaymentSheet(context, b.sale.id),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Record'),
            ),
            child: b.payments.isEmpty
                ? Text(
                    'Record each check or transfer from the buyer to keep the balance right.',
                    style: theme.textTheme.bodySmall,
                  )
                : Column(
                    children: [
                      for (final p in b.payments)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(p.reference.isEmpty ? 'Payment' : p.reference),
                          subtitle: Text(Fmt.date(p.date)),
                          trailing: Text(Fmt.money(p.amount), style: theme.textTheme.labelLarge),
                          onTap: () => openPaymentSheet(context, b.sale.id, payment: p),
                        ),
                      const Divider(),
                      Row(
                        children: [
                          Expanded(child: Text('Total received', style: theme.textTheme.titleSmall)),
                          Text(Fmt.money(r.payments.received), style: theme.textTheme.titleSmall),
                        ],
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 20),
          Text('Loads', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          if (b.tickets.isEmpty)
            const EmptyHint(
              icon: Icons.document_scanner_outlined,
              title: 'No tickets yet',
              message: 'Photograph each scale ticket as it comes in. Stumpbook reads it on your phone and checks it against the contract.',
            )
          else
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final t in b.tickets) TicketTile(bundle: b, ticket: t, flags: r.flagsByTicket[t.id] ?? const []),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Starts a new ticket: photo with OCR, or typed in.
Future<void> addTicket(BuildContext context, SaleBundle b) async {
  final services = context.read<AppServices>();
  final choice = await showModalBottomSheet<String>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Photograph a ticket'),
            subtitle: Text(services.ocr.isAvailable ? 'Stumpbook reads it on your phone' : 'Saved with the load'),
            onTap: () => Navigator.pop(context, 'camera'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose a photo'),
            onTap: () => Navigator.pop(context, 'gallery'),
          ),
          ListTile(
            leading: const Icon(Icons.keyboard_outlined),
            title: const Text('Type it in'),
            onTap: () => Navigator.pop(context, 'manual'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  if (choice == 'manual') {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => TicketScreen(bundle: b)));
    return;
  }
  String? path;
  try {
    path = await services.device.captureTicketPhoto(fromCamera: choice == 'camera');
  } catch (e) {
    if (context.mounted) toast(context, 'Could not get the photo ($e).');
    return;
  }
  if (path == null || !context.mounted) return;
  String? text;
  if (services.ocr.isAvailable) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 20),
            Expanded(child: Text('Reading the ticket…')),
          ],
        ),
      ),
    );
    try {
      text = await services.ocr.recognize(path);
    } catch (_) {
      text = null;
    }
    if (context.mounted) Navigator.pop(context);
  }
  if (!context.mounted) return;
  final draft = TicketParser(defaultRule: b.sale.logRule.unit).parse(text ?? '');
  final saved = await Navigator.push<bool>(
    context,
    MaterialPageRoute<bool>(
      builder: (_) => TicketScreen(bundle: b, photoPath: path, ocrText: text, draft: draft),
    ),
  );
  if (saved != true) await services.device.deletePhoto(path);
}

class TicketTile extends StatelessWidget {
  const TicketTile({super.key, required this.bundle, required this.ticket, required this.flags});

  final SaleBundle bundle;
  final ScaleTicket ticket;
  final List<TicketFlag> flags;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = ticket;
    final worst = flags.isEmpty ? null : flags.map((f) => f.severity).reduce((a, b) => a.index <= b.index ? a : b);
    final color = worst == null ? theme.colorScheme.primary : toneColor(context, severityTone(worst));
    final vol = t.effectiveVolume;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.12),
        foregroundColor: color,
        child: Icon(
          worst == null ? (t.entryMode == EntryMode.scan ? Icons.receipt_long : Icons.edit_note) : severityIcon(worst),
        ),
      ),
      title: Text('${t.displayNumber} · ${t.product.label}', maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [Fmt.dateShort(t.date), if (vol != null) Fmt.volume(vol, t.unit), if (t.mill.isNotEmpty) t.mill].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(Fmt.money0(t.effectiveAmount), style: theme.textTheme.labelLarge),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => TicketScreen(bundle: bundle, ticket: t),
        ),
      ),
    );
  }
}

class _FlagTile extends StatelessWidget {
  const _FlagTile({required this.bundle, required this.flag, this.acknowledged = false});

  final SaleBundle bundle;
  final TicketFlag flag;
  final bool acknowledged;

  @override
  Widget build(BuildContext context) {
    final color = acknowledged ? toneColor(context, Tone.neutral) : toneColor(context, severityTone(flag.severity));
    return ListTile(
      leading: Icon(acknowledged ? Icons.check_circle_outline : severityIcon(flag.severity), color: color),
      title: Text(flag.title, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
      subtitle: Text(flag.detail, maxLines: 2, overflow: TextOverflow.ellipsis),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => FlagSheet(saleId: bundle.sale.id, flag: flag),
      ),
    );
  }
}
