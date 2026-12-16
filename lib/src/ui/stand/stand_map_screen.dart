import 'dart:convert';

import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../domain/geo.dart';
import '../../domain/models.dart';
import '../../services/device_services.dart';
import '../../state/app_state.dart';
import '../common/fields.dart';
import '../common/format.dart';
import '../common/widgets.dart';

/// Raster basemaps from the USGS National Map: public domain and free to use.
class Basemaps {
  Basemaps._();

  static String style({required bool imagery}) => jsonEncode({
    'version': 8,
    'name': imagery ? 'USGS imagery' : 'USGS topo',
    'sources': {
      'base': {
        'type': 'raster',
        'tiles': [
          imagery
              ? 'https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryTopo/MapServer/tile/{z}/{y}/{x}'
              : 'https://basemap.nationalmap.gov/arcgis/rest/services/USGSTopo/MapServer/tile/{z}/{y}/{x}',
        ],
        'tileSize': 256,
        'maxzoom': 16,
        'attribution': 'USGS The National Map',
      },
    },
    'layers': [
      {
        'id': 'background',
        'type': 'background',
        'paint': {'background-color': '#dfe6d8'},
      },
      {'id': 'base', 'type': 'raster', 'source': 'base'},
    ],
  });

  /// Rough centers of each state, to open the map somewhere sensible.
  static const Map<String, (double, double)> stateCenters = {
    'AL': (32.8, -86.8),
    'AK': (64.7, -152.0),
    'AZ': (34.3, -111.7),
    'AR': (34.9, -92.4),
    'CA': (37.2, -119.5),
    'CO': (39.0, -105.5),
    'CT': (41.6, -72.7),
    'DE': (39.0, -75.5),
    'FL': (28.6, -82.4),
    'GA': (32.7, -83.4),
    'HI': (20.8, -156.3),
    'ID': (44.4, -114.6),
    'IL': (40.0, -89.2),
    'IN': (39.9, -86.3),
    'IA': (42.1, -93.5),
    'KS': (38.5, -98.4),
    'KY': (37.5, -85.3),
    'LA': (31.1, -92.0),
    'ME': (45.4, -69.2),
    'MD': (39.0, -76.8),
    'MA': (42.3, -71.8),
    'MI': (44.3, -85.4),
    'MN': (46.3, -94.3),
    'MS': (32.7, -89.7),
    'MO': (38.4, -92.5),
    'MT': (47.0, -109.6),
    'NE': (41.5, -99.8),
    'NV': (39.3, -116.6),
    'NH': (43.7, -71.6),
    'NJ': (40.2, -74.7),
    'NM': (34.4, -106.1),
    'NY': (42.9, -75.5),
    'NC': (35.5, -79.4),
    'ND': (47.5, -100.5),
    'OH': (40.3, -82.8),
    'OK': (35.6, -97.5),
    'OR': (43.9, -120.6),
    'PA': (40.9, -77.8),
    'RI': (41.7, -71.5),
    'SC': (33.9, -80.9),
    'SD': (44.4, -100.2),
    'TN': (35.9, -86.4),
    'TX': (31.5, -99.3),
    'UT': (39.3, -111.7),
    'VT': (44.1, -72.7),
    'VA': (37.5, -78.9),
    'WA': (47.4, -120.5),
    'WV': (38.6, -80.6),
    'WI': (44.6, -89.9),
    'WY': (43.0, -107.6),
  };
}

/// Draws a stand boundary by tapping corners on the map or by walking the
/// line and adding GPS points.
class StandMapScreen extends StatefulWidget {
  const StandMapScreen({super.key, required this.bundle, this.stand});

  final SaleBundle bundle;
  final Stand? stand;

  @override
  State<StandMapScreen> createState() => _StandMapScreenState();
}

class _StandMapScreenState extends State<StandMapScreen> {
  late List<GeoPoint> _points = [...?widget.stand?.boundary];
  late String _name = widget.stand?.name ?? 'Stand ${widget.bundle.stands.length + 1}';
  late double? _acresOverride = widget.stand?.acresOverride;
  late String _notes = widget.stand?.notes ?? '';
  bool _imagery = true;
  bool _locating = false;
  MapLibreMapController? _map;
  bool _styleReady = false;

  double get _mappedAcres => Geo.areaAcres(_points);

  List<Stand> get _others => widget.bundle.stands.where((s) => s.id != widget.stand?.id && s.hasBoundary).toList();

  CameraPosition _initialCamera() {
    final focus = _points.isNotEmpty ? _points : _others.expand((s) => s.boundary).toList();
    if (focus.isNotEmpty) {
      final c = Geo.bounds(focus)!.center;
      return CameraPosition(target: LatLng(c.latitude, c.longitude), zoom: 15);
    }
    final plots = widget.bundle.plots.where((p) => p.location != null).toList();
    if (plots.isNotEmpty) {
      final p = plots.first.location!;
      return CameraPosition(target: LatLng(p.latitude, p.longitude), zoom: 15);
    }
    final center = Basemaps.stateCenters[widget.bundle.sale.stateCode] ?? (39.8, -98.6);
    return CameraPosition(
      target: LatLng(center.$1, center.$2),
      zoom: Basemaps.stateCenters.containsKey(widget.bundle.sale.stateCode) ? 6.5 : 3.5,
    );
  }

  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null) return;
    _styleReady = false;
    await map.addGeoJsonSource('others', _othersGeoJson());
    await map.addFillLayer('others', 'others-fill', const FillLayerProperties(fillColor: '#7A5230', fillOpacity: 0.18));
    await map.addLineLayer(
      'others',
      'others-line',
      const LineLayerProperties(lineColor: '#F3E3C3', lineWidth: 2, lineDasharray: [2, 2]),
    );
    await map.addGeoJsonSource('draft-area', _areaGeoJson());
    await map.addFillLayer(
      'draft-area',
      'draft-fill',
      const FillLayerProperties(fillColor: '#D9A441', fillOpacity: 0.28),
    );
    await map.addGeoJsonSource('draft-line', _lineGeoJson());
    await map.addLineLayer('draft-line', 'draft-line', const LineLayerProperties(lineColor: '#FFFFFF', lineWidth: 3));
    await map.addGeoJsonSource('draft-points', _pointsGeoJson());
    await map.addCircleLayer(
      'draft-points',
      'draft-points',
      const CircleLayerProperties(
        circleRadius: 7,
        circleColor: '#D9A441',
        circleStrokeColor: '#FFFFFF',
        circleStrokeWidth: 2,
      ),
    );
    _styleReady = true;
    final focus = _points.length >= 2 ? _points : _others.expand((s) => s.boundary).toList();
    if (focus.length >= 2) {
      final b = Geo.bounds(focus)!;
      await map.moveCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(southwest: LatLng(b.south, b.west), northeast: LatLng(b.north, b.east)),
          left: 48,
          top: 140,
          right: 48,
          bottom: 160,
        ),
      );
    }
  }

  Map<String, dynamic> _fc(List<Map<String, dynamic>> features) => {'type': 'FeatureCollection', 'features': features};

  Map<String, dynamic> _feature(Map<String, dynamic> geometry) => {
    'type': 'Feature',
    'properties': <String, dynamic>{},
    'geometry': geometry,
  };

  List<List<double>> _ring(List<GeoPoint> pts) => [...pts.map((p) => p.toJson()), pts.first.toJson()];

  Map<String, dynamic> _othersGeoJson() => _fc([
    for (final s in _others)
      _feature({
        'type': 'Polygon',
        'coordinates': [_ring(s.boundary)],
      }),
  ]);

  Map<String, dynamic> _areaGeoJson() => _fc([
    if (_points.length >= 3)
      _feature({
        'type': 'Polygon',
        'coordinates': [_ring(_points)],
      }),
  ]);

  Map<String, dynamic> _lineGeoJson() => _fc([
    if (_points.length >= 2)
      _feature({
        'type': 'LineString',
        'coordinates': _points.length >= 3 ? _ring(_points) : _points.map((p) => p.toJson()).toList(),
      }),
  ]);

  Map<String, dynamic> _pointsGeoJson() => _fc([
    for (final p in _points) _feature({'type': 'Point', 'coordinates': p.toJson()}),
  ]);

  Future<void> _refresh() async {
    setState(() {});
    final map = _map;
    if (map == null || !_styleReady) return;
    await map.setGeoJsonSource('draft-area', _areaGeoJson());
    await map.setGeoJsonSource('draft-line', _lineGeoJson());
    await map.setGeoJsonSource('draft-points', _pointsGeoJson());
  }

  void _add(GeoPoint p) {
    _points = [..._points, p];
    _refresh();
  }

  Future<void> _addMyLocation() async {
    setState(() => _locating = true);
    try {
      final p = await context.read<AppServices>().device.currentLocation();
      _add(p);
      await _map?.animateCamera(CameraUpdate.newLatLngZoom(LatLng(p.latitude, p.longitude), 16));
    } on DeviceException catch (e) {
      if (mounted) toast(context, e.message);
    } catch (e) {
      if (mounted) toast(context, 'Could not get your location ($e).');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final stand =
        (widget.stand ??
                Stand(id: newId(), saleId: widget.bundle.sale.id, name: _name, sortOrder: widget.bundle.stands.length))
            .copyWith(
              name: _name.trim().isEmpty ? 'Stand' : _name.trim(),
              boundary: _points,
              acresOverride: _acresOverride,
              clearAcresOverride: _acresOverride == null,
              notes: _notes,
            );
    await state.update(stand.saleId, (r) => r.saveStand(stand));
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final stand = widget.stand;
    if (stand == null) return;
    final ok = await confirm(
      context,
      title: 'Delete ${stand.name}?',
      message: 'The boundary and acreage are removed. Plots stay in the sale.',
    );
    if (!ok || !mounted) return;
    await context.read<AppState>().update(stand.saleId, (r) => r.deleteStand(stand));
    if (mounted) Navigator.pop(context);
  }

  Future<void> _editDetails() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Stand details', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextValueField(
                label: 'Name',
                value: _name,
                capitalization: TextCapitalization.words,
                onChanged: (v) => setState(() => _name = v),
              ),
              const SizedBox(height: 12),
              NumberField(
                label: 'Acres from a survey or deed (optional)',
                helper: 'Used instead of the mapped ${Fmt.acres(_mappedAcres)} when set.',
                value: _acresOverride,
                suffix: 'ac',
                onChanged: (v) => setState(() => _acresOverride = v),
              ),
              const SizedBox(height: 12),
              TextValueField(label: 'Notes', value: _notes, maxLines: 3, onChanged: (v) => setState(() => _notes = v)),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
            ],
          ),
        ),
      ),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final services = context.read<AppServices>();
    final theme = Theme.of(context);
    final crossing = Geo.isSelfIntersecting(_points);
    final acres = _acresOverride ?? _mappedAcres;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.stand == null ? 'New stand' : 'Edit stand'),
        actions: [
          IconButton(tooltip: 'Stand details', onPressed: _editDetails, icon: const Icon(Icons.tune)),
          if (widget.stand != null)
            IconButton(tooltip: 'Delete stand', onPressed: _delete, icon: const Icon(Icons.delete_outline)),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: _points.length >= 3 || _acresOverride != null ? _save : null,
              child: const Text('Save'),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: services.mapsSupported
                ? MapLibreMap(
                    styleString: Basemaps.style(imagery: _imagery),
                    initialCameraPosition: _initialCamera(),
                    onMapCreated: (c) => _map = c,
                    onStyleLoadedCallback: _onStyleLoaded,
                    onMapClick: (_, latLng) => _add(GeoPoint(latLng.latitude, latLng.longitude)),
                    compassEnabled: true,
                    rotateGesturesEnabled: false,
                    tiltGesturesEnabled: false,
                    attributionButtonPosition: AttributionButtonPosition.bottomLeft,
                    trackCameraPosition: false,
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(16, 120, 16, 120),
                    child: Column(
                      children: [
                        StandSketch(
                          stands: [
                            ..._others,
                            if (_points.length >= 3) Stand(id: 'draft', saleId: '', name: _name, boundary: _points),
                          ],
                          highlight: 'draft',
                          height: 220,
                        ),
                        const SizedBox(height: 12),
                        const Callout(
                          text: 'The map needs Android or iOS. You can still add GPS points or enter acres from a survey under Stand details.',
                        ),
                      ],
                    ),
                  ),
          ),
          Positioned(
            left: 12,
            right: 12,
            top: 12,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_name, style: theme.textTheme.titleMedium, overflow: TextOverflow.ellipsis),
                          Text(
                            _points.isEmpty
                                ? 'Tap the map at each corner of the stand, or walk the line and add GPS points.'
                                : '${Fmt.plural(_points.length, 'corner')}${_acresOverride != null ? ' · survey acres' : ''}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (acres > 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 8, right: 8),
                        child: Text(Fmt.acres(acres), style: theme.textTheme.headlineSmall),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (crossing)
            const Positioned(
              left: 12,
              right: 12,
              top: 96,
              child: Callout(
                tone: Tone.warning,
                icon: Icons.warning_amber_rounded,
                text: 'The boundary crosses itself, so the acreage is wrong. Undo back to the last good corner.',
              ),
            ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 16,
            child: SafeArea(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _ToolButton(
                        icon: Icons.undo,
                        label: 'Undo',
                        onPressed: _points.isEmpty
                            ? null
                            : () {
                                _points = _points.sublist(0, _points.length - 1);
                                _refresh();
                              },
                      ),
                      _ToolButton(
                        icon: Icons.delete_sweep_outlined,
                        label: 'Clear',
                        onPressed: _points.isEmpty
                            ? null
                            : () {
                                _points = [];
                                _refresh();
                              },
                      ),
                      _ToolButton(
                        icon: _locating ? Icons.hourglass_top : Icons.my_location,
                        label: 'GPS point',
                        onPressed: _locating ? null : _addMyLocation,
                      ),
                      if (services.mapsSupported)
                        _ToolButton(
                          icon: Icons.layers_outlined,
                          label: _imagery ? 'Topo' : 'Imagery',
                          onPressed: () => setState(() {
                            _imagery = !_imagery;
                            _styleReady = false;
                          }),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({required this.icon, required this.label, required this.onPressed});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final color = onPressed == null ? Theme.of(context).disabledColor : Theme.of(context).colorScheme.primary;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 2),
            Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}
