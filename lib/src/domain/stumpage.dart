import 'catalog.dart';

/// US states, for the sale's location and its stumpage region.
const Map<String, String> usStates = {
  'AL': 'Alabama',
  'AK': 'Alaska',
  'AZ': 'Arizona',
  'AR': 'Arkansas',
  'CA': 'California',
  'CO': 'Colorado',
  'CT': 'Connecticut',
  'DE': 'Delaware',
  'FL': 'Florida',
  'GA': 'Georgia',
  'HI': 'Hawaii',
  'ID': 'Idaho',
  'IL': 'Illinois',
  'IN': 'Indiana',
  'IA': 'Iowa',
  'KS': 'Kansas',
  'KY': 'Kentucky',
  'LA': 'Louisiana',
  'ME': 'Maine',
  'MD': 'Maryland',
  'MA': 'Massachusetts',
  'MI': 'Michigan',
  'MN': 'Minnesota',
  'MS': 'Mississippi',
  'MO': 'Missouri',
  'MT': 'Montana',
  'NE': 'Nebraska',
  'NV': 'Nevada',
  'NH': 'New Hampshire',
  'NJ': 'New Jersey',
  'NM': 'New Mexico',
  'NY': 'New York',
  'NC': 'North Carolina',
  'ND': 'North Dakota',
  'OH': 'Ohio',
  'OK': 'Oklahoma',
  'OR': 'Oregon',
  'PA': 'Pennsylvania',
  'RI': 'Rhode Island',
  'SC': 'South Carolina',
  'SD': 'South Dakota',
  'TN': 'Tennessee',
  'TX': 'Texas',
  'UT': 'Utah',
  'VT': 'Vermont',
  'VA': 'Virginia',
  'WA': 'Washington',
  'WV': 'West Virginia',
  'WI': 'Wisconsin',
  'WY': 'Wyoming',
};

/// Broad timber markets with similar species, units and log rules.
enum StumpageRegion {
  south('South', 'Pine and hardwood, mostly sold by the ton.', LogRule.doyle),
  centralHardwoods('Central hardwoods', 'Oak, poplar, walnut and other hardwoods, sold per MBF Doyle.', LogRule.doyle),
  northeast('Northeast', 'Northern hardwoods and white pine, often per MBF International.', LogRule.international),
  lakeStates('Lake States', 'Aspen, red pine and northern hardwoods, per cord and MBF Scribner.', LogRule.scribner),
  west('West', 'Douglas-fir, hemlock and pine, per MBF Scribner.', LogRule.scribner);

  const StumpageRegion(this.label, this.description, this.defaultRule);
  final String label;
  final String description;
  final LogRule defaultRule;
}

const Map<StumpageRegion, List<String>> _regionStates = {
  StumpageRegion.south: ['AL', 'AR', 'FL', 'GA', 'LA', 'MS', 'NC', 'SC', 'TX', 'OK', 'VA'],
  StumpageRegion.centralHardwoods: ['OH', 'IN', 'IL', 'MO', 'KY', 'WV', 'TN', 'IA', 'KS', 'NE'],
  StumpageRegion.northeast: ['PA', 'NY', 'NJ', 'MD', 'DE', 'CT', 'RI', 'MA', 'VT', 'NH', 'ME'],
  StumpageRegion.lakeStates: ['MN', 'WI', 'MI', 'ND'],
  StumpageRegion.west: ['WA', 'OR', 'CA', 'ID', 'MT', 'WY', 'CO', 'NM', 'AZ', 'UT', 'NV', 'AK', 'HI', 'SD'],
};

/// A price range in an example sheet.
class ReferencePrice {
  const ReferencePrice(this.product, this.unit, this.low, this.high);
  final Product product;
  final VolumeUnit unit;
  final double low;
  final double high;
}

/// A published stumpage price report for a state.
class StateReport {
  const StateReport({required this.title, required this.publisher, required this.frequency, this.note = ''});

  final String title;
  final String publisher;
  final String frequency;
  final String note;

  /// What to type into a search engine to find the latest edition.
  String get searchHint => '$publisher $title';
}

/// Example prices and where to find real ones.
///
/// Stumpage prices change every quarter and differ by county, mill distance,
/// log quality and sale size. Stumpbook ships *example* ranges only so the
/// valuation screens work out of the box; every sheet is labeled as an
/// example until the owner enters prices from their state's latest report.
class StumpageReference {
  StumpageReference._();

  static const String exampleSource = 'Example range — replace with your state report';

  static StumpageRegion regionFor(String stateCode) {
    for (final e in _regionStates.entries) {
      if (e.value.contains(stateCode)) return e.key;
    }
    return StumpageRegion.centralHardwoods;
  }

  /// The log rule most reports in the state use.
  static LogRule defaultRuleFor(String stateCode) {
    if (stateCode == 'PA' || stateCode == 'MD') return LogRule.doyle;
    return regionFor(stateCode).defaultRule;
  }

  static List<ReferencePrice> examplePrices(StumpageRegion region) {
    const t = VolumeUnit.ton;
    const d = VolumeUnit.mbfDoyle;
    const i = VolumeUnit.mbfInternational;
    const s = VolumeUnit.mbfScribner;
    const c = VolumeUnit.cord;
    const saw = ProductClass.sawtimber;
    const pulp = ProductClass.pulpwood;
    const cns = ProductClass.chipNSaw;
    switch (region) {
      case StumpageRegion.south:
        return const [
          ReferencePrice(Product('pine', saw), t, 20, 32),
          ReferencePrice(Product('pine', cns), t, 12, 20),
          ReferencePrice(Product('pine', pulp), t, 6, 13),
          ReferencePrice(Product('mixed_hardwood', saw), t, 22, 40),
          ReferencePrice(Product('white_oak', saw), t, 30, 60),
          ReferencePrice(Product('mixed_hardwood', pulp), t, 5, 11),
        ];
      case StumpageRegion.centralHardwoods:
        return const [
          ReferencePrice(Product('red_oak', saw), d, 250, 550),
          ReferencePrice(Product('white_oak', saw), d, 300, 800),
          ReferencePrice(Product('yellow_poplar', saw), d, 120, 280),
          ReferencePrice(Product('hard_maple', saw), d, 250, 500),
          ReferencePrice(Product('soft_maple', saw), d, 120, 280),
          ReferencePrice(Product('black_cherry', saw), d, 250, 700),
          ReferencePrice(Product('black_walnut', saw), d, 700, 2000),
          ReferencePrice(Product('hickory', saw), d, 120, 280),
          ReferencePrice(Product('mixed_hardwood', saw), d, 120, 300),
          ReferencePrice(Product('mixed_hardwood', pulp), t, 3, 10),
        ];
      case StumpageRegion.northeast:
        return const [
          ReferencePrice(Product('red_oak', saw), i, 250, 600),
          ReferencePrice(Product('hard_maple', saw), i, 250, 600),
          ReferencePrice(Product('black_cherry', saw), i, 250, 700),
          ReferencePrice(Product('yellow_poplar', saw), i, 100, 250),
          ReferencePrice(Product('white_pine', saw), i, 80, 220),
          ReferencePrice(Product('hemlock', saw), i, 40, 120),
          ReferencePrice(Product('spruce_fir', saw), i, 120, 260),
          ReferencePrice(Product('mixed_hardwood', saw), i, 100, 260),
          ReferencePrice(Product('mixed_hardwood', pulp), t, 3, 10),
        ];
      case StumpageRegion.lakeStates:
        return const [
          ReferencePrice(Product('red_pine', saw), s, 150, 320),
          ReferencePrice(Product('red_pine', pulp), c, 30, 60),
          ReferencePrice(Product('aspen', pulp), c, 25, 55),
          ReferencePrice(Product('white_pine', saw), s, 100, 250),
          ReferencePrice(Product('red_oak', saw), s, 200, 500),
          ReferencePrice(Product('hard_maple', saw), s, 200, 450),
          ReferencePrice(Product('mixed_hardwood', saw), s, 100, 260),
          ReferencePrice(Product('mixed_hardwood', pulp), c, 10, 30),
        ];
      case StumpageRegion.west:
        return const [
          ReferencePrice(Product('douglas_fir', saw), s, 350, 650),
          ReferencePrice(Product('hemlock', saw), s, 200, 400),
          ReferencePrice(Product('ponderosa', saw), s, 120, 300),
          ReferencePrice(Product('cedar', saw), s, 500, 1100),
          ReferencePrice(Product('mixed_softwood', saw), s, 150, 350),
          ReferencePrice(Product('mixed_softwood', pulp), t, 1, 6),
        ];
    }
  }

  static const _timberMartSouth = StateReport(
    title: 'Timber Mart-South stumpage report',
    publisher: 'Timber Mart-South (Univ. of Georgia Warnell School)',
    frequency: 'Quarterly, by subscription; extension offices often share it',
    note: 'Southern pine and hardwood prices per ton for two sub-regions of each state.',
  );

  /// Reports that owners in each state commonly use. Report names change;
  /// the search hint finds the current edition.
  static const Map<String, List<StateReport>> reports = {
    'AL': [_timberMartSouth],
    'AR': [_timberMartSouth],
    'FL': [_timberMartSouth],
    'GA': [_timberMartSouth],
    'NC': [_timberMartSouth],
    'SC': [_timberMartSouth],
    'VA': [_timberMartSouth],
    'TN': [_timberMartSouth],
    'OK': [_timberMartSouth],
    'MS': [
      StateReport(
        title: 'Mississippi Timber Price Report',
        publisher: 'Mississippi State University Extension',
        frequency: 'Quarterly',
      ),
      _timberMartSouth,
    ],
    'TX': [
      StateReport(title: 'Texas Timber Price Trends', publisher: 'Texas A&M Forest Service', frequency: 'Bimonthly'),
      _timberMartSouth,
    ],
    'LA': [
      StateReport(
        title: 'Quarterly Report of Forest Products',
        publisher: 'Louisiana Department of Agriculture & Forestry',
        frequency: 'Quarterly',
        note: 'Average stumpage values used for severance tax.',
      ),
      _timberMartSouth,
    ],
    'PA': [
      StateReport(
        title: 'Pennsylvania Timber Market Report',
        publisher: 'Penn State Extension',
        frequency: 'Quarterly',
        note: 'Hardwood sawtimber per MBF by region of the state.',
      ),
    ],
    'OH': [
      StateReport(
        title: 'Ohio Timber Price Report',
        publisher: 'Ohio State University Extension',
        frequency: 'Twice a year',
      ),
    ],
    'IN': [
      StateReport(
        title: 'Indiana Forest Products Price Report and Trend Analysis',
        publisher: 'Purdue University / Indiana DNR',
        frequency: 'Yearly',
      ),
    ],
    'MO': [
      StateReport(
        title: 'Missouri Timber Price Trends',
        publisher: 'Missouri Department of Conservation',
        frequency: 'Quarterly',
      ),
    ],
    'WV': [
      StateReport(
        title: 'West Virginia Timber Market Report',
        publisher: 'West Virginia Division of Forestry',
        frequency: 'Twice a year',
      ),
    ],
    'NY': [StateReport(title: 'Stumpage Price Report', publisher: 'New York State DEC', frequency: 'Twice a year')],
    'VT': [
      StateReport(
        title: 'Stumpage Price Report',
        publisher: 'Vermont Dept. of Forests, Parks & Recreation',
        frequency: 'Twice a year',
      ),
    ],
    'NH': [
      StateReport(
        title: 'Stumpage Values (timber tax)',
        publisher: 'New Hampshire Department of Revenue Administration',
        frequency: 'Twice a year',
      ),
    ],
    'ME': [StateReport(title: 'Stumpage Price Report', publisher: 'Maine Forest Service', frequency: 'Yearly')],
    'WI': [
      StateReport(title: 'Timber stumpage rates', publisher: 'Wisconsin DNR (Forest Tax program)', frequency: 'Yearly'),
    ],
    'MI': [StateReport(title: 'Timber sale stumpage reports', publisher: 'Michigan DNR', frequency: 'Quarterly')],
    'MN': [StateReport(title: 'Public stumpage price review', publisher: 'Minnesota DNR', frequency: 'Yearly')],
    'WA': [
      StateReport(
        title: 'Stumpage value tables (timber excise tax)',
        publisher: 'Washington Department of Revenue',
        frequency: 'Twice a year',
      ),
    ],
    'OR': [
      StateReport(
        title: 'Log price information',
        publisher: 'Oregon Department of Forestry',
        frequency: 'Quarterly',
        note: 'Delivered log prices; subtract logging and hauling for stumpage.',
      ),
    ],
    'CA': [
      StateReport(
        title: 'Harvest value schedules (timber yield tax)',
        publisher: 'California Department of Tax and Fee Administration',
        frequency: 'Twice a year',
      ),
    ],
  };

  static const _general = StateReport(
    title: 'Timber price report',
    publisher: 'Your state forestry agency or extension service',
    frequency: 'Varies',
    note: 'Ask your service forester which report local mills follow.',
  );

  static List<StateReport> reportsFor(String stateCode) => reports[stateCode] ?? const [_general];
}
