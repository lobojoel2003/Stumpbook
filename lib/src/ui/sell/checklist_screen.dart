import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../domain/models.dart';
import '../../services/pdf/reports.dart';
import '../../state/app_state.dart';
import '../common/widgets.dart';
import '../sale/sale_screen.dart';

/// What the contract should cover, section by section.
class ChecklistScreen extends StatelessWidget {
  const ChecklistScreen({super.key, required this.saleId});
  final String saleId;

  @override
  Widget build(BuildContext context) {
    final b = context.watch<AppState>().bundle(saleId);
    if (b == null) return const Scaffold();
    final theme = Theme.of(context);
    final sections = <String, List<ChecklistItem>>{};
    for (final item in b.checklist) {
      sections.putIfAbsent(item.section, () => []).add(item);
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contract checklist'),
        actions: [
          IconButton(
            tooltip: 'Share as PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () async {
              final services = context.read<AppServices>();
              final bytes = await Reports(await services.fonts()).checklist(b);
              await Printing.sharePdf(bytes: bytes, filename: '${fileSlug(b.sale.name)}-contract-checklist.pdf');
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          ProgressRow(
            label: '${b.checklistDone} of ${b.checklist.length} covered',
            fraction: b.checklist.isEmpty ? 0 : b.checklistDone / b.checklist.length,
            trailing: b.checklist.isEmpty ? '' : '${(b.checklistDone * 100 / b.checklist.length).round()}%',
          ),
          const SizedBox(height: 10),
          const Callout(
            icon: Icons.balance,
            text: 'Use this list with your forester and attorney when you review the contract. It is a prompt, not legal advice.',
          ),
          for (final entry in sections.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
              child: Text(entry.key, style: theme.textTheme.titleLarge),
            ),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(children: [for (final item in entry.value) _ItemTile(item: item)]),
            ),
          ],
        ],
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({required this.item});
  final ChecklistItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.read<AppState>();
    Future<void> save(ChecklistItem i) => state.update(i.saleId, (r) => r.saveChecklistItem(i));
    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      leading: Checkbox(
        value: item.done,
        onChanged: (v) => save(item.copyWith(done: v ?? false)),
      ),
      title: Text(
        item.title,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: item.done ? theme.colorScheme.onSurfaceVariant : null,
        ),
      ),
      subtitle: item.note.isEmpty ? null : Text(item.note, style: theme.textTheme.bodySmall),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.detail, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 8),
        TextButton.icon(
          icon: const Icon(Icons.edit_note, size: 18),
          label: Text(item.note.isEmpty ? 'Add a note' : 'Edit note'),
          onPressed: () async {
            final controller = TextEditingController(text: item.note);
            final note = await showDialog<String>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(item.title),
                content: TextField(
                  controller: controller,
                  autofocus: true,
                  maxLines: 4,
                  decoration: const InputDecoration(hintText: 'e.g. "Section 7, page 3" or "Ask buyer"'),
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, controller.text.trim()),
                    child: const Text('Save'),
                  ),
                ],
              ),
            );
            if (note != null) await save(item.copyWith(note: note));
          },
        ),
      ],
    );
  }
}
