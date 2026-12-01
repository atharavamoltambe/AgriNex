import 'package:flutter/material.dart';
import 'package:beej2bazaar_mobile/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/offline_sync_repository.dart';
import '../../../data/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';

class IrrigationScreen extends StatefulWidget {
  const IrrigationScreen({super.key});

  @override
  State<IrrigationScreen> createState() => _IrrigationScreenState();
}

class _IrrigationScreenState extends State<IrrigationScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;
  bool _logging = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await context.read<OfflineSyncRepository>().fetchWithCache('irrigation_intel', '/irrigation/intelligence');
      if (mounted) setState(() => _data = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _logTwoTapIrrigation() async {
    setState(() => _logging = true);
    try {
      final nextMm = ((_data?['next_irrigation']?['water_mm'] as num?)?.toDouble() ?? 18.0);
      await context.read<ApiClient>().post('/irrigation/log', body: {
        'farm_id': _data?['farm_id'],
        'quantity_mm': nextMm > 0 ? nextMm : 18.0,
        'method': _data?['irrigation_method'] ?? 'Drip',
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Irrigation logged! Seasonal water budget updated.')),
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _logging = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final next = _data?['next_irrigation'] as Map<String, dynamic>?;
    final budget = _data?['seasonal_water_budget'] as Map<String, dynamic>?;
    final days = (_data?['daily_balance'] as List<dynamic>?) ?? [];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.irrigationTitle)),
      body: Column(
        children: [
          const OfflineStatusBanner(),
          Expanded(
            child: AsyncStateView(
              isLoading: _loading,
              error: _error,
              onRetry: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_data?['monsoon_transition_mode'] == true)
                    Card(
                      color: AppTheme.bone,
                      child: ListTile(
                        leading: const Icon(Icons.thunderstorm, color: AppTheme.emerald),
                        title: Text((_data?['monsoon_banner'] ?? l10n.monsoonBanner).toString()),
                      ),
                    ),
                  if (_data?['waterlogging_warning'] == true)
                    Card(
                      color: AppTheme.vermilion.withValues(alpha: 0.12),
                      child: ListTile(
                        leading: const Icon(Icons.warning_amber, color: AppTheme.vermilion),
                        title: Text((_data?['waterlogging_message'] ?? 'Waterlogging risk').toString()),
                      ),
                    ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Water Stress Score: ${_data?['water_stress_score'] ?? 0}/100 (${_data?['stress_level'] ?? 'Low'})',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 6),
                          Text((_data?['early_warning_message'] ?? '').toString()),
                          const Divider(height: 20),
                          Text('Next Irrigation: ${next?['date'] ?? 'Not needed this week'} • ${next?['water_mm'] ?? 0} mm (${next?['pump_runtime'] ?? '--'})'),
                          Text('Best Power Hours: ${next?['recommended_power_window'] ?? '22:00 - 06:00'}'),
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            onPressed: _logging ? null : _logTwoTapIrrigation,
                            icon: const Icon(Icons.water_drop),
                            label: Text(_logging ? 'Logging...' : l10n.logIrrigation),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (budget != null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Seasonal Water Budget (${_data?['crop_name']})', style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: ((budget['progress_pct'] as num?)?.toDouble() ?? 0) / 100.0,
                              minHeight: 10,
                            ),
                            const SizedBox(height: 6),
                            Text('Used ${budget['used_mm']} mm of ${budget['target_mm']} mm (${budget['progress_pct']}%)'),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text('7-Day Soil Water Balance', style: Theme.of(context).textTheme.titleMedium),
                  ...days.map((raw) {
                    final d = raw as Map<String, dynamic>;
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          d['irrigate'] == true ? Icons.water_drop : Icons.check_circle_outline,
                          color: d['irrigate'] == true ? AppTheme.skyBlue : AppTheme.primaryGreen,
                        ),
                        title: Text('${d['date']} • Soil: ${d['soil_water_mm']} mm'),
                        subtitle: Text('ETc: ${d['etc_mm']} mm | Rain: ${d['effective_rain_mm']} mm'),
                        trailing: Text(
                          d['irrigate'] == true ? '${d['recommended_mm']} mm' : 'Skip',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
