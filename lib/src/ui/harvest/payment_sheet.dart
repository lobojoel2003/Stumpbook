import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../common/fields.dart';

Future<void> openPaymentSheet(BuildContext context, String saleId, {Payment? payment}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => PaymentSheet(saleId: saleId, payment: payment),
);

class PaymentSheet extends StatefulWidget {
  const PaymentSheet({super.key, required this.saleId, this.payment});

  final String saleId;
  final Payment? payment;

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet> {
  late DateTime? _date = widget.payment?.date ?? DateTime.now();
  late double? _amount = widget.payment?.amount;
  late String _reference = widget.payment?.reference ?? '';
  late String _note = widget.payment?.note ?? '';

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
            widget.payment == null ? 'Record a payment' : 'Edit payment',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 14),
          NumberField(label: 'Amount', prefix: '\$', value: _amount, onChanged: (v) => setState(() => _amount = v)),
          const SizedBox(height: 12),
          DateField(
            label: 'Date received',
            value: _date,
            allowClear: false,
            onChanged: (d) => setState(() => _date = d),
          ),
          const SizedBox(height: 12),
          TextValueField(
            label: 'Check number or reference',
            value: _reference,
            onChanged: (v) => setState(() => _reference = v),
          ),
          const SizedBox(height: 12),
          TextValueField(label: 'Note', value: _note, onChanged: (v) => setState(() => _note = v)),
          const SizedBox(height: 16),
          Row(
            children: [
              if (widget.payment != null)
                TextButton(
                  onPressed: () async {
                    await state.update(widget.saleId, (r) => r.deletePayment(widget.payment!));
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: const Text('Delete'),
                ),
              const Spacer(),
              FilledButton(
                onPressed: _amount == null || _amount! <= 0 || _date == null
                    ? null
                    : () async {
                        final p = Payment(
                          id: widget.payment?.id ?? newId(),
                          saleId: widget.saleId,
                          date: _date!,
                          amount: _amount!,
                          reference: _reference.trim(),
                          note: _note.trim(),
                        );
                        await state.update(widget.saleId, (r) => r.savePayment(p));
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
