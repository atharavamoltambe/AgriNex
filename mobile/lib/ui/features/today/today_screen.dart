import 'package:flutter/material.dart';
import 'package:beej2bazaar_mobile/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/auth_controller.dart';
import '../../../data/repositories/offline_sync_repository.dart';
import '../../../data/services/voice_readout_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  final VoiceReadoutService _tts = VoiceReadoutService();
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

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
      final res = await context.read<OfflineSyncRepository>().fetchWithCache('today_dashboard', '/today');
      if (mounted) setState(() => _data = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _speakSummary(String langCode) {
    final wx = _data?['weather_summary'] as Map<String, dynamic>?;
    final irr = _data?['irrigation_status'] as Map<String, dynamic>?;
    final items = (_data?['urgent_items'] as List<dynamic>?) ?? [];
    final summary = StringBuffer();
    if (wx != null) {
      summary.write('Today temperature ${wx['temp_min']} to ${wx['temp_max']} degrees, rainfall ${wx['precipitation']} millimeters. ');
    }
    if (irr != null) {
      summary.write('Water stress is ${irr['stress_level']}. ');
    }
    for (final item in items.take(3)) {
      summary.write('${item['title']}. ${item['subtitle']}. ');
    }
    _tts.speak(summary.toString(), languageCode: langCode);
  }

  Color _severityColor(String severity) => switch (severity) {
        'critical' || 'high' => AppTheme.alertRed,
        'medium' => AppTheme.warmAmber,
        _ => AppTheme.primaryGreen,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.watch<AuthController>();
    final name = (auth.user?.name.isNotEmpty ?? false) ? auth.user!.name : 'Farmer';

    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset('assets/images/app_logo.png', fit: BoxFit.cover),
          ),
        ),
        title: Text(l10n.todayGreeting(name)),
        actions: [
          IconButton(
            tooltip: l10n.voiceReadout,
            icon: const Icon(Icons.volume_up),
            onPressed: _data == null ? null : () => _speakSummary(auth.localeCode),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: Column(
        children: [
          const OfflineStatusBanner(),
          Expanded(
            child: AsyncStateView(
              isLoading: _loading,
              error: _error,
              onRetry: _load,
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _buildWeatherAndIrrigationRow(l10n),
                    const SizedBox(height: 12),
                    _buildQuickActions(l10n),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(l10n.urgentActionsTitle, style: Theme.of(context).textTheme.titleLarge),
                        TextButton(
                          onPressed: () => context.push('/weather'),
                          child: Text(l10n.seeAll),
                        ),
                      ],
                    ),
                    ..._buildUrgentCards(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeatherAndIrrigationRow(AppLocalizations l10n) {
    final wx = _data?['weather_summary'] as Map<String, dynamic>?;
    final irr = _data?['irrigation_status'] as Map<String, dynamic>?;
    final nextIrr = irr?['next_irrigation'] as Map<String, dynamic>?;
    final monsoon = (irr?['monsoon_transition_mode'] as bool?) ?? false;

    return Column(
      children: [
        if (monsoon)
          Card(
            color: const Color(0xFFE0F2FE),
            child: ListTile(
              leading: const Icon(Icons.thunderstorm, color: AppTheme.skyBlue),
              title: Text(l10n.monsoonBanner, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.wb_sunny_outlined, color: AppTheme.warmAmber, size: 20),
                          const SizedBox(width: 6),
                          Expanded(child: Text(l10n.weatherSummary, style: const TextStyle(fontWeight: FontWeight.w700))),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        wx != null ? '${wx['temp_min']}° - ${wx['temp_max']}°C' : '--',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                      Text(wx != null ? 'Rain: ${wx['precipitation']} mm' : ''),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => context.push('/irrigation'),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.water_drop, color: AppTheme.skyBlue, size: 20),
                            const SizedBox(width: 6),
                            Expanded(child: Text(l10n.waterStress, style: const TextStyle(fontWeight: FontWeight.w700))),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          irr != null ? '${irr['stress_level']} (${irr['water_stress_score']}%)' : '--',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          nextIrr?['date'] != null ? '${l10n.nextIrrigation}: ${nextIrr!['date']}' : 'No rush today',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickActions(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.quickActionsTitle, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _QuickActionButton(
                icon: Icons.camera_alt,
                label: l10n.scanPlant,
                color: AppTheme.primaryGreen,
                onTap: () => context.go('/crops?tab=health'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickActionButton(
                icon: Icons.currency_rupee,
                label: l10n.logExpense,
                color: AppTheme.warmAmber,
                onTap: () => context.go('/money'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickActionButton(
                icon: Icons.opacity,
                label: l10n.logIrrigation,
                color: AppTheme.skyBlue,
                onTap: () => context.push('/irrigation'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _buildUrgentCards() {
    final items = (_data?['urgent_items'] as List<dynamic>?) ?? [];
    if (items.isEmpty) {
      return [
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('All clear today! Keep monitoring your field and logging expenses.'),
          ),
        ),
      ];
    }
    return items.map((raw) {
      final item = raw as Map<String, dynamic>;
      final sev = (item['severity'] ?? 'medium').toString();
      return Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: _severityColor(sev).withValues(alpha: 0.14),
            child: Icon(Icons.priority_high, color: _severityColor(sev)),
          ),
          title: Text((item['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text((item['subtitle'] ?? '').toString()),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            final route = (item['route'] ?? '/today').toString();
            if (route == '/money' || route == '/crops' || route == '/farm') {
              context.go(route);
            } else {
              context.push(route);
            }
          },
        ),
      );
    }).toList();
  }
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minHeight: 78),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
