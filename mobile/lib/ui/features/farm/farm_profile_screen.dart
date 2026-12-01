import 'package:flutter/material.dart';
import 'package:beej2bazaar_mobile/l10n/app_localizations.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/offline_sync_repository.dart';
import '../../../data/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';

class FarmProfileScreen extends StatefulWidget {
  const FarmProfileScreen({super.key});

  @override
  State<FarmProfileScreen> createState() => _FarmProfileScreenState();
}

class _FarmProfileScreenState extends State<FarmProfileScreen> {
  List<Map<String, dynamic>> _farms = [];
  Map<String, dynamic>? _soil;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final syncRepo = context.read<OfflineSyncRepository>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await syncRepo.fetchListWithCache('farms_list', '/farms');
      _farms = list.cast<Map<String, dynamic>>();
      if (_farms.isNotEmpty) {
        final primaryId = _farms.first['id'].toString();
        _soil = await syncRepo.fetchWithCache('soil_$primaryId', '/farms/$primaryId/soil');
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openAddFarmDialog() async {
    final nameCtrl = TextEditingController(text: 'Main Plot');
    final areaCtrl = TextEditingController(text: '2.0');
    final districtCtrl = TextEditingController(text: 'Pune');
    final stateCtrl = TextEditingController(text: 'Maharashtra');
    final villageCtrl = TextEditingController();
    String unit = 'acre';
    String waterSource = 'Borewell';
    String irrMethod = 'Drip';
    double? lat;
    double? lng;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Add Farm Plot', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Plot Name')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: areaCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Farm Area'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: unit,
                        decoration: const InputDecoration(labelText: 'Unit'),
                        items: const ['acre', 'hectare', 'bigha', 'guntha']
                            .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                            .toList(),
                        onChanged: (v) => setModalState(() => unit = v ?? 'acre'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      final perm = await Geolocator.requestPermission();
                      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return;
                      final pos = await Geolocator.getCurrentPosition();
                      setModalState(() {
                        lat = pos.latitude;
                        lng = pos.longitude;
                      });
                    } catch (_) {}
                  },
                  icon: const Icon(Icons.my_location),
                  label: Text(lat != null ? 'GPS: ${lat!.toStringAsFixed(3)}, ${lng!.toStringAsFixed(3)}' : 'Use GPS Location'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: stateCtrl, decoration: const InputDecoration(labelText: 'State'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: districtCtrl, decoration: const InputDecoration(labelText: 'District'))),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: villageCtrl, decoration: const InputDecoration(labelText: 'Village')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: waterSource,
                  decoration: const InputDecoration(labelText: 'Water Source'),
                  items: const ['Borewell', 'Open Well', 'Canal', 'Farm Pond', 'Rain-fed']
                      .map((w) => DropdownMenuItem(value: w, child: Text(w)))
                      .toList(),
                  onChanged: (v) => setModalState(() => waterSource = v ?? 'Borewell'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: irrMethod,
                  decoration: const InputDecoration(labelText: 'Irrigation Method'),
                  items: const ['Drip', 'Sprinkler', 'Flood', 'Rain-fed']
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) => setModalState(() => irrMethod = v ?? 'Drip'),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    await context.read<ApiClient>().post('/farms', body: {
                      'name': nameCtrl.text.trim(),
                      'area_value': double.tryParse(areaCtrl.text) ?? 1.0,
                      'area_unit': unit,
                      'water_source': waterSource,
                      'irrigation_method': irrMethod,
                      'state': stateCtrl.text.trim(),
                      'district': districtCtrl.text.trim(),
                      'village': villageCtrl.text.trim(),
                      'lat': lat,
                      'lng': lng,
                      'current_crop_name': 'Soybean',
                    });
                    if (ctx.mounted) Navigator.pop(ctx);
                    _load();
                  },
                  child: const Text('Save Farm Plot'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _uploadSoilReport(String farmId) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 1600);
    if (picked == null || !mounted) return;
    final extracted = await context.read<ApiClient>().uploadMultipart(
      '/farms/$farmId/soil-report',
      fileField: 'file',
      filePath: picked.path,
    ) as Map<String, dynamic>;
    if (!mounted) return;
    _openSoilConfirmDialog(farmId, extracted);
  }

  Future<void> _openSoilConfirmDialog(String farmId, Map<String, dynamic> initial) async {
    final phCtrl = TextEditingController(text: initial['ph']?.toString() ?? '');
    final nCtrl = TextEditingController(text: initial['n']?.toString() ?? '');
    final pCtrl = TextEditingController(text: initial['p']?.toString() ?? '');
    final kCtrl = TextEditingController(text: initial['k']?.toString() ?? '');
    final ocCtrl = TextEditingController(text: initial['oc']?.toString() ?? '');
    String soilType = (initial['soil_type'] ?? 'Black').toString();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Soil Values'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (initial['message'] != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(initial['message'].toString(), style: const TextStyle(fontSize: 12)),
                ),
              DropdownButtonFormField<String>(
                initialValue: const ['Black', 'Alluvial', 'Red', 'Loamy', 'Clayey', 'Sandy'].contains(soilType) ? soilType : 'Black',
                decoration: const InputDecoration(labelText: 'Soil Type'),
                items: const ['Black', 'Alluvial', 'Red', 'Loamy', 'Clayey', 'Sandy']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => soilType = v ?? 'Black',
              ),
              const SizedBox(height: 8),
              TextField(controller: phCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'pH (e.g. 6.8)')),
              const SizedBox(height: 8),
              TextField(controller: nCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nitrogen N (kg/ha)')),
              const SizedBox(height: 8),
              TextField(controller: pCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Phosphorus P (kg/ha)')),
              const SizedBox(height: 8),
              TextField(controller: kCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Potassium K (kg/ha)')),
              const SizedBox(height: 8),
              TextField(controller: ocCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Organic Carbon (%)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              await context.read<ApiClient>().put('/farms/$farmId/soil', body: {
                'soil_type': soilType,
                'ph': double.tryParse(phCtrl.text),
                'n': double.tryParse(nCtrl.text),
                'p': double.tryParse(pCtrl.text),
                'k': double.tryParse(kCtrl.text),
                'oc': double.tryParse(ocCtrl.text),
                'source': initial['report_file_path'] != null ? 'report' : 'manual',
                'report_file_path': initial['report_file_path'],
                'confirmed_by_farmer': true,
              });
              if (ctx.mounted) Navigator.pop(ctx);
              _load();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.farmProfileTitle),
        actions: [
          IconButton(icon: const Icon(Icons.add), onPressed: _openAddFarmDialog),
        ],
      ),
      body: Column(
        children: [
          const OfflineStatusBanner(),
          Expanded(
            child: AsyncStateView(
              isLoading: _loading,
              error: _error,
              isEmpty: _farms.isEmpty,
              emptyMessage: 'No farm plot added yet. Tap + to add your farm.',
              onRetry: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  ..._farms.map((farm) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text((farm['name'] ?? 'Farm').toString(), style: Theme.of(context).textTheme.titleLarge),
                                  Chip(label: Text('${farm['area_value']} ${farm['area_unit']}')),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text('${farm['village'] ?? ''} ${farm['district'] ?? ''}, ${farm['state'] ?? ''}'),
                              Text('Water: ${farm['water_source']} • Method: ${farm['irrigation_method']}'),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _uploadSoilReport(farm['id'].toString()),
                                      icon: const Icon(Icons.upload_file),
                                      label: Text(l10n.uploadSoilReport),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () => _openSoilConfirmDialog(farm['id'].toString(), _soil ?? {}),
                                      child: const Text('Edit Soil'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )),
                  if (_soil != null)
                    Card(
                      color: AppTheme.bone,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.terrain, color: AppTheme.walnutBrown),
                                const SizedBox(width: 8),
                                Text(
                                  'Soil Profile (${_soil!['soil_type']})',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.walnutBrown,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'pH: ${_soil!['ph'] ?? '--'} | N: ${_soil!['n'] ?? '--'} | P: ${_soil!['p'] ?? '--'} | K: ${_soil!['k'] ?? '--'} | OC: ${_soil!['oc'] ?? '--'}%',
                              style: const TextStyle(color: AppTheme.bottleGreen, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddFarmDialog,
        icon: const Icon(Icons.add_location_alt),
        label: Text(l10n.addFarm),
      ),
    );
  }
}
