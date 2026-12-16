import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/harvest_check.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../common/format.dart';
import '../common/widgets.dart';
import 'ticket_screen.dart';

/// One flagged problem, with the loads involved and a way to explain it.
class FlagSheet extends StatefulWidget {
  const FlagSheet({super.key, required this.saleId, required this.flag});

  final String saleId;
  final TicketFlag flag;

  @override
  State<FlagSheet> createState() => _FlagSheetState();
}

class _FlagSheetState extends State<FlagSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final b = state.bundle(widget.saleId);
    if (b == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final f = widget.flag;
    FlagAck? ack;
    for (final a in b.acks) {
      if (a.flagKey == f.key) ack = a;
    }
    final tickets = [
      for (final t in b.tickets)
        if (f.ticketIds.contains(t.id)) t,
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Pill(
                ack == null ? f.severity.label : 'Explained',
                tone: ack == null ? severityTone(f.severity) : Tone.neutral,
                icon: ack == null ? severityIcon(f.severity) : Icons.check_circle_outline,
              ),
            ),
            const SizedBox(height: 10),
            Text(f.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(f.detail, style: theme.textTheme.bodyMedium),
            if (tickets.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('Loads', style: theme.textTheme.titleSmall),
              for (final t in tickets)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: Text('${t.displayNumber} · ${t.product.label}'),
                  subtitle: Text('${Fmt.date(t.date)}${t.mill.isEmpty ? '' : ' · ${t.mill}'}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => TicketScreen(bundle: b, ticket: t),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            if (ack != null) ...[
              Callout(
                tone: Tone.neutral,
                icon: Icons.notes,
                title: 'Explained ${Fmt.date(ack.at)}',
                text: ack.note.isEmpty ? 'No note.' : ack.note,
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () async {
                  await state.update(widget.saleId, (r) => r.deleteAck(widget.saleId, f.key));
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Reopen'),
              ),
            ] else ...[
              TextField(
                controller: _note,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Explanation (optional)',
                  hintText: 'e.g. "Ticket 4113 voided, truck broke down"',
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: () async {
                  final ack = FlagAck(
                    saleId: widget.saleId,
                    flagKey: f.key,
                    note: _note.text.trim(),
                    at: DateTime.now(),
                  );
                  await state.update(widget.saleId, (r) => r.saveAck(ack));
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Mark as explained'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
