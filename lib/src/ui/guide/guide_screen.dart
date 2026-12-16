import 'package:material_ui/material_ui.dart';

import '../common/widgets.dart';

class GuideStep {
  const GuideStep(this.title, this.summary, this.points, this.inApp, this.icon);
  final String title;
  final String summary;
  final List<String> points;
  final String inApp;
  final IconData icon;
}

/// How a timber sale works, in plain language.
class TimberSaleGuide {
  TimberSaleGuide._();

  static const steps = [
    GuideStep(
      'Know what you have',
      'Walk the woods, find your property lines, and decide what you want the land to look like after the harvest.',
      [
        'Pull the deed, survey and tax map. Know where your corners are before anyone else does.',
        'Write down your goals: income, wildlife, a healthier stand, a view, or room to regrow.',
        'A sale is a once-in-a-generation decision. There is rarely a reason to sign the first offer.',
      ],
      'Create a sale and draw each stand on the map to get its acreage.',
      Icons.explore_outlined,
    ),
    GuideStep(
      'Get a forester on your side',
      'A consulting forester works for you, not the buyer: they mark the trees, estimate the volume and run the bid.',
      [
        'Research cited by University of Wisconsin Extension found owners who used a forester to run their sale received 23% more.',
        'Consulting foresters are usually paid a percentage of the sale. Your state forestry agency also has service foresters, often free for a first visit.',
        'Ask for references from other landowners, and whether they buy timber themselves. They should not.',
      ],
      'Import your forester\'s cruise as a CSV so every later number is measured against it.',
      Icons.badge_outlined,
    ),
    GuideStep(
      'Mark and cruise the timber',
      'Paint the sale boundary and the trees for sale, then measure a sample of them to estimate volume by species and product.',
      [
        'Boundary paint and tree paint at the stump let you prove later what was sold.',
        'A cruise measures diameter at breast height (4½ ft) and merchantable height on sample plots, then expands to the whole stand.',
        'Owner plots give a rough estimate. For a big or valuable sale, a professional cruise is worth its cost.',
      ],
      'Record fixed-radius or prism plots on your phone. Stumpbook computes volume per acre and the sampling error.',
      Icons.straighten,
    ),
    GuideStep(
      'Estimate what it is worth',
      'Stumpage is the price buyers pay for standing trees. Multiply your volumes by the price range in your state\'s latest report.',
      [
        'Prices vary with distance to the mill, log quality, volume per acre, access, season and local demand.',
        'Reports are averages. Your sale may land above or below them; a range is the honest answer.',
        'Ask your forester which report local mills follow, and update the prices before you set expectations.',
      ],
      'The Sell tab turns your cruise into a low–high value range from your price sheet.',
      Icons.sell_outlined,
    ),
    GuideStep(
      'Sell by sealed bid',
      'Send a notice of sale to as many buyers as you can, show them the timber, and open sealed bids on a set date.',
      [
        'Competition is what raises the price. Your state forestry agency or extension office can share a list of buyers.',
        'Lump sum: one price paid before cutting. Simple, and the buyer carries the volume risk.',
        'Pay-as-cut: a price per ton, MBF or cord, paid as loads are scaled. You must track every load.',
        'You may reject any and all bids. Say so in the notice.',
      ],
      'Build a sealed-bid package (notice, map, volume table, terms and bid form) as a PDF to print or email.',
      Icons.gavel,
    ),
    GuideStep(
      'Sign a written contract',
      'Never sell on a handshake. The contract protects your land long after the price is agreed.',
      [
        'It should name the boundaries, the trees sold, the price and payment schedule, and your state\'s best management practices.',
        'Require insurance, a performance bond, and a numbered load ticket on every truck for pay-as-cut sales.',
        'Have an attorney read it, especially if it is the buyer\'s form.',
      ],
      'Work through the contract checklist, then enter the signed terms and prices.',
      Icons.description_outlined,
    ),
    GuideStep(
      'Watch every load',
      'On a pay-as-cut sale your income is the sum of the scale tickets. Check them as they come in, not at the end.',
      [
        'Give the logger a numbered load-ticket book. Each truck carries one; each load gets a mill scale ticket that refers to it.',
        'A missing load-ticket number is the first sign of a load you were not paid for.',
        'Check gross − tare = net, the product, and the price against the contract. Visit the job.',
      ],
      'Photograph each ticket. Stumpbook reads it, keeps a running tally against the cruise and payments, and flags gaps and mismatches.',
      Icons.local_shipping_outlined,
    ),
    GuideStep(
      'Close out and keep records',
      'Walk the site with your forester before the bond is returned, and keep everything for your tax return.',
      [
        'Check roads, landings, stream crossings and residual trees against the contract. Get a written release.',
        'Timber held more than a year is often taxed as a capital gain, and your timber basis can reduce the gain.',
        'The National Timber Tax website (timbertax.org) explains the rules. Talk to a tax adviser before you file.',
      ],
      'Export the harvest report and a backup of your sale.',
      Icons.task_alt,
    ),
  ];

  static const glossary = [
    (
      'Stumpage',
      'The value of standing timber, paid to the owner. Mills pay more for delivered logs; the difference covers logging and hauling.',
    ),
    ('MBF', 'A thousand board feet. A board foot is 12″ × 12″ × 1″ of lumber.'),
    (
      'Doyle, Scribner, International',
      'Log rules: formulas for the board feet in a log. Doyle gives the lowest numbers for small logs, International the highest. Always ask which rule a price uses.',
    ),
    ('Cord', 'A stack of wood 4 × 4 × 8 feet. Used for pulpwood in some regions.'),
    ('DBH', 'Diameter at breast height, 4½ feet above the ground on the uphill side.'),
    ('Cruise', 'A sample-based estimate of the volume of timber, by species and product.'),
    (
      'Prism / BAF',
      'A wedge of glass used for point sampling. Its basal area factor (BAF) converts a count of "in" trees to basal area per acre.',
    ),
    (
      'Load ticket',
      'A numbered ticket from the owner\'s book that travels with each truck from the landing to the mill.',
    ),
    ('Scale ticket', 'The mill\'s record of a load: weight or log scale, product and date.'),
    (
      'Performance bond',
      'Money the buyer posts to guarantee the contract terms are met, returned after final inspection.',
    ),
    ('BMPs', 'Best management practices: your state\'s guidelines for protecting water and soil during logging.'),
    ('SMZ', 'Streamside management zone: a buffer along streams where harvesting is limited.'),
  ];
}

class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Timber sale guide')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text('How a timber sale works', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 6),
          Text(
            'Eight steps, from the first walk in the woods to the final inspection. '
            'This is general information, not legal, tax or forestry advice.',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < TimberSaleGuide.steps.length; i++) ...[
            _StepCard(index: i + 1, step: TimberSaleGuide.steps[i]),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 8),
          Text('Words you will hear', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (final (term, meaning) in TimberSaleGuide.glossary)
                  ListTile(
                    title: Text(term, style: theme.textTheme.titleSmall),
                    subtitle: Text(meaning),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.index, required this.step});
  final int index;
  final GuideStep step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primaryContainer,
          foregroundColor: theme.colorScheme.onPrimaryContainer,
          child: Text('$index', style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        title: Text(step.title, style: theme.textTheme.titleMedium),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(step.summary, style: theme.textTheme.bodySmall),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          for (final p in step.points)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6, right: 10),
                    child: Icon(Icons.circle, size: 6, color: theme.colorScheme.primary),
                  ),
                  Expanded(child: Text(p, style: theme.textTheme.bodyMedium)),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Callout(icon: step.icon, tone: Tone.ok, title: 'In Stumpbook', text: step.inApp),
        ],
      ),
    );
  }
}
