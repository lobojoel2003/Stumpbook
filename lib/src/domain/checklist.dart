/// A checklist item before it belongs to a sale.
class ChecklistTemplateItem {
  const ChecklistTemplateItem(this.key, this.section, this.title, this.detail);
  final String key;
  final String section;
  final String title;
  final String detail;
}

/// What a written timber sale contract should cover.
///
/// Drawn from the contract checklists that state extension services publish.
/// It is a prompt for a conversation with a forester and an attorney, not
/// legal advice.
class ContractChecklist {
  ContractChecklist._();

  static const sections = [
    'Before you sell',
    'Property & boundaries',
    'Price & payment',
    'Harvest practices',
    'Insurance & liability',
    'Performance & closing',
  ];

  static const List<ChecklistTemplateItem> template = [
    // Before you sell
    ChecklistTemplateItem(
      'forester',
      'Before you sell',
      'Talk to a consulting or service forester',
      'A forester who works for you, not the buyer, can mark the trees, cruise the volume and run the bid. Owners who use one are paid more on average.',
    ),
    ChecklistTemplateItem(
      'goals',
      'Before you sell',
      'Write down what you want the woods to look like afterwards',
      'Wildlife, regeneration, aesthetics, future income. The harvest prescription should follow from these goals, not from the buyer.',
    ),
    ChecklistTemplateItem(
      'tax_basis',
      'Before you sell',
      'Ask a tax adviser about timber basis and capital gains',
      'Timber held more than a year is usually a capital asset, and the timber basis you establish can reduce the taxable gain. Keep this app\'s records for the return.',
    ),
    // Property & boundaries
    ChecklistTemplateItem(
      'legal_description',
      'Property & boundaries',
      'Legal description of the property is in the contract',
      'Reference the deed, tax parcel or survey and attach a map of the sale area.',
    ),
    ChecklistTemplateItem(
      'boundaries_marked',
      'Property & boundaries',
      'Sale boundaries and property lines are marked on the ground',
      'Paint or flagging, with a color named in the contract. Walk the lines with the buyer and the logger before cutting.',
    ),
    ChecklistTemplateItem(
      'neighbors',
      'Property & boundaries',
      'Neighbors along the line agree where it is',
      'Cutting a neighbor\'s trees can bring double or triple damages under state timber trespass laws.',
    ),
    ChecklistTemplateItem(
      'trees_identified',
      'Property & boundaries',
      'The trees being sold are identified exactly',
      'Painted at stump and breast height, a diameter limit, or every tree inside the boundary. State what is not for sale.',
    ),
    ChecklistTemplateItem(
      'title',
      'Property & boundaries',
      'You hold clear title to the timber',
      'Check for co-owners, mortgages or past timber deeds that need to sign or release.',
    ),
    // Price & payment
    ChecklistTemplateItem(
      'price',
      'Price & payment',
      'Price is stated per product, or as one lump sum',
      'Pay-as-cut: a price per ton, MBF or cord for every product, with the log rule named. Lump sum: the full amount before cutting starts.',
    ),
    ChecklistTemplateItem(
      'payment_schedule',
      'Price & payment',
      'Payment schedule and late-payment terms',
      'For pay-as-cut, how many days after scaling each load is paid, and what happens if payment is late.',
    ),
    ChecklistTemplateItem(
      'scale_tickets',
      'Price & payment',
      'Copies of every scale ticket go to you',
      'Name the mills or scale sites, require a numbered load ticket on every truck, and a copy of each mill ticket with each payment.',
    ),
    ChecklistTemplateItem(
      'deposit',
      'Price & payment',
      'Down payment or deposit',
      'Commonly 10% of the bid, credited against the final payment.',
    ),
    // Harvest practices
    ChecklistTemplateItem(
      'bmps',
      'Harvest practices',
      'Your state\'s forestry best management practices (BMPs)',
      'Streamside management zones, stream crossings, skid trail grades and water bars. Name the state BMP manual in the contract.',
    ),
    ChecklistTemplateItem(
      'roads_landings',
      'Harvest practices',
      'Location of roads, skid trails and landings',
      'Mark them on the sale map, and say how they are seeded or closed when the job ends.',
    ),
    ChecklistTemplateItem(
      'utilization',
      'Harvest practices',
      'Utilization standards',
      'Maximum stump height, minimum top diameter, and what happens to tops.',
    ),
    ChecklistTemplateItem(
      'residual_damage',
      'Harvest practices',
      'Protection of trees that are not for sale',
      'Damage to residual trees, fences, gates, crops and buildings is repaired or paid for.',
    ),
    ChecklistTemplateItem(
      'wet_weather',
      'Harvest practices',
      'Shutdown in wet weather',
      'Your forester can stop logging when soils are too wet to work without rutting.',
    ),
    // Insurance & liability
    ChecklistTemplateItem(
      'liability_insurance',
      'Insurance & liability',
      'Buyer and logger carry general liability insurance',
      'Ask for certificates of insurance naming you before work starts.',
    ),
    ChecklistTemplateItem(
      'workers_comp',
      'Insurance & liability',
      'Workers\' compensation insurance',
      'Without it, an injured logger may look to the landowner.',
    ),
    ChecklistTemplateItem(
      'indemnity',
      'Insurance & liability',
      'Buyer indemnifies you',
      'The buyer holds you harmless for injuries and damage caused by the harvest.',
    ),
    ChecklistTemplateItem(
      'fire',
      'Insurance & liability',
      'Fire prevention and suppression',
      'Who pays for fires started by the operation.',
    ),
    // Performance & closing
    ChecklistTemplateItem(
      'performance_bond',
      'Performance & closing',
      'Performance bond',
      'Cash or a bond, returned when the job is finished and the site passes inspection.',
    ),
    ChecklistTemplateItem(
      'term',
      'Performance & closing',
      'Contract period and extensions',
      'A start and end date, and what an extension costs.',
    ),
    ChecklistTemplateItem(
      'assignment',
      'Performance & closing',
      'No assignment or subcontracting without your consent',
      'You chose this buyer; the contract should not pass to someone else without your agreement.',
    ),
    ChecklistTemplateItem(
      'title_transfer',
      'Performance & closing',
      'When ownership of the timber passes to the buyer',
      'Usually when it is paid for. Uncut timber reverts to you when the contract ends.',
    ),
    ChecklistTemplateItem(
      'disputes',
      'Performance & closing',
      'How disputes are settled',
      'Arbitration or mediation, and which state\'s law applies.',
    ),
    ChecklistTemplateItem(
      'closeout',
      'Performance & closing',
      'Final inspection and release',
      'Walk the site with your forester before the bond is returned and sign a written release.',
    ),
    ChecklistTemplateItem(
      'attorney',
      'Performance & closing',
      'An attorney has read the contract',
      'Especially the buyer\'s standard form. Stumpbook is not legal advice.',
    ),
  ];
}
