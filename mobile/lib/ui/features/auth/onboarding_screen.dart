import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/auth_controller.dart';
import '../../../data/services/api_client.dart';
import '../../core/theme/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _currentStep = 1;
  bool _loadingCrops = false;
  bool _submitting = false;
  String? _error;

  final _nameCtrl = TextEditingController();
  final _stateCtrl = TextEditingController(text: 'Maharashtra');
  final _districtCtrl = TextEditingController(text: 'Nashik');
  final _talukaCtrl = TextEditingController(text: 'Lasalgaon');
  final _villageCtrl = TextEditingController();
  final _farmSizeCtrl = TextEditingController(text: '2.0');

  String _language = 'Marathi';
  String _soilType = 'Black Clay Soil (Regur)';
  String _irrigation = 'Drip';
  final List<String> _selectedGoals = ['Maximize Yield'];

  List<Map<String, dynamic>> _crops = [];
  String _currentCropId = '';
  String _growthStage = 'Sowing / Germination';
  DateTime? _sowingDate;
  DateTime? _expectedHarvest;

  static const _goalOptions = [
    'Maximize Yield',
    'Save Water / Reduce Costs',
    'Reduce Chemical Sprays',
    'Organic Cultivation',
    'Pest & Disease Security',
  ];

  static const _soilOptions = [
    'Black Clay Soil (Regur)',
    'Red Sandy Loam',
    'Laterite / Gravelly',
    'Alluvial / Loamy Silts',
    'Clay Loam',
  ];

  static const _irrigationOptions = [
    'Drip',
    'Sprinkler',
    'Borewell / Flood',
    'Canal Fed',
    'Rainfed Only',
  ];

  static const _growthStages = [
    'Sowing / Germination',
    'Vegetative Development',
    'Flowering',
    'Bulb Development',
    'Fruit Development / Ripening',
  ];

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthController>().user;
    if (user != null && user.name.isNotEmpty) {
      _nameCtrl.text = user.name;
    }
    _fetchCrops();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _stateCtrl.dispose();
    _districtCtrl.dispose();
    _talukaCtrl.dispose();
    _villageCtrl.dispose();
    _farmSizeCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchCrops() async {
    setState(() => _loadingCrops = true);
    try {
      final resp = await context.read<ApiClient>().get('/crop/all');
      if (resp is List && mounted) {
        setState(() {
          _crops = resp.cast<Map<String, dynamic>>();
          if (_crops.isNotEmpty) {
            _currentCropId = (_crops.first['id'] ?? '').toString();
          }
        });
      }
    } catch (_) {
      // Allow continuing without active crop if offline.
    } finally {
      if (mounted) setState(() => _loadingCrops = false);
    }
  }

  void _toggleGoal(String goal) {
    setState(() {
      if (_selectedGoals.contains(goal)) {
        _selectedGoals.remove(goal);
      } else {
        _selectedGoals.add(goal);
      }
    });
  }

  void _nextStep() {
    setState(() => _error = null);
    if (_currentStep == 1) {
      if (_nameCtrl.text.trim().isEmpty ||
          _stateCtrl.text.trim().isEmpty ||
          _districtCtrl.text.trim().isEmpty ||
          _talukaCtrl.text.trim().isEmpty ||
          _villageCtrl.text.trim().isEmpty) {
        setState(() => _error = 'Please fill in all location details and name.');
        return;
      }
    }
    if (_currentStep == 2) {
      final sizeVal = double.tryParse(_farmSizeCtrl.text.trim());
      if (sizeVal == null || sizeVal <= 0) {
        setState(() => _error = 'Please enter a valid farm size greater than 0.');
        return;
      }
      if (_selectedGoals.isEmpty) {
        setState(() => _error = 'Please select at least one farming goal.');
        return;
      }
    }
    setState(() => _currentStep += 1);
  }

  String _formatDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  String _displayDate(DateTime? d) {
    if (d == null) return 'dd-mm-yyyy';
    final day = d.day.toString().padLeft(2, '0');
    final m = d.month.toString().padLeft(2, '0');
    final y = d.year.toString().padLeft(4, '0');
    return '$day-$m-$y';
  }

  Future<void> _pickDate({required bool isSowing}) async {
    final now = DateTime.now();
    final initial = (isSowing ? _sowingDate : _expectedHarvest) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 3),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isSowing) {
          _sowingDate = picked;
        } else {
          _expectedHarvest = picked;
        }
      });
    }
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _submitting = true;
    });

    final payload = <String, dynamic>{
      'full_name': _nameCtrl.text.trim(),
      'language': _language,
      'state': _stateCtrl.text.trim(),
      'district': _districtCtrl.text.trim(),
      'taluka': _talukaCtrl.text.trim(),
      'village': _villageCtrl.text.trim(),
      'farm_size': double.parse(_farmSizeCtrl.text.trim()),
      'farm_unit': 'acre',
      'soil_type': _soilType,
      'irrigation': _irrigation,
      'farming_goals': List<String>.from(_selectedGoals),
      'current_crop_id': _currentCropId.isNotEmpty ? _currentCropId : null,
      'growth_stage': _currentCropId.isNotEmpty ? _growthStage : null,
      'sowing_date': _currentCropId.isNotEmpty && _sowingDate != null
          ? _formatDate(_sowingDate!)
          : null,
      'expected_harvest': _currentCropId.isNotEmpty && _expectedHarvest != null
          ? _formatDate(_expectedHarvest!)
          : null,
    };

    try {
      await context.read<AuthController>().submitOnboarding(payload);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Onboarding submission failed. Check your data and retry.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.boneLight,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 30,
                          height: 30,
                          color: AppTheme.pureWhite,
                          padding: const EdgeInsets.all(2),
                          child: Image.asset('assets/images/app_logo.png', fit: BoxFit.contain),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Agrinex Onboarding',
                        style: TextStyle(
                          color: AppTheme.bottleGreen,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: _submitting ? null : () => context.read<AuthController>().logout(),
                    child: const Text(
                      'Logout / Exit',
                      style: TextStyle(
                        color: AppTheme.walnutBrown,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 10),
              child: Row(
                children: [
                  _buildStepCircle(1),
                  _buildStepLine(1),
                  _buildStepCircle(2),
                  _buildStepLine(2),
                  _buildStepCircle(3),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppTheme.pureWhite,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppTheme.emerald.withValues(alpha: 0.08)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_currentStep == 1) _buildStep1(),
                      if (_currentStep == 2) _buildStep2(),
                      if (_currentStep == 3) _buildStep3(),
                      if (_error != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.vermilion.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.vermilion.withValues(alpha: 0.25)),
                          ),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: AppTheme.vermilion,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      const Divider(height: 1),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (_currentStep > 1)
                            TextButton.icon(
                              onPressed: _submitting
                                  ? null
                                  : () => setState(() => _currentStep -= 1),
                              icon: const Icon(Icons.chevron_left, size: 18),
                              label: const Text('Back'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppTheme.walnutBrown,
                              ),
                            )
                          else
                            const SizedBox.shrink(),
                          if (_currentStep < 3)
                            ElevatedButton.icon(
                              onPressed: _nextStep,
                              icon: const Text('CONTINUE'),
                              label: const Icon(Icons.chevron_right, size: 18),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.emerald,
                                foregroundColor: AppTheme.pureWhite,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            )
                          else
                            ElevatedButton.icon(
                              onPressed: _submitting ? null : _submit,
                              icon: _submitting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppTheme.pureWhite,
                                      ),
                                    )
                                  : const Text('SUBMIT & FINISH'),
                              label: _submitting
                                  ? const Text('Saving...')
                                  : const Icon(Icons.chevron_right, size: 18),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.emerald,
                                foregroundColor: AppTheme.pureWhite,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'AGRINEX DECISION ENGINE v1.0.0',
                style: TextStyle(
                  color: AppTheme.walnutBrown.withValues(alpha: 0.55),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepCircle(int step) {
    final isCurrent = _currentStep == step;
    final isDone = _currentStep > step;
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isCurrent
            ? AppTheme.emerald
            : isDone
                ? AppTheme.emerald.withValues(alpha: 0.2)
                : AppTheme.pureWhite,
        border: Border.all(
          color: isCurrent || isDone
              ? AppTheme.emerald
              : AppTheme.walnutBrown.withValues(alpha: 0.2),
        ),
      ),
      child: Text(
        '$step',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w900,
          color: isCurrent
              ? AppTheme.pureWhite
              : isDone
                  ? AppTheme.emerald
                  : AppTheme.walnutBrown,
        ),
      ),
    );
  }

  Widget _buildStepLine(int step) {
    final isDone = _currentStep > step;
    return Expanded(
      child: Container(
        height: 2.5,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: isDone ? AppTheme.emerald : AppTheme.walnutBrown.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }

  Widget _buildHeader(IconData icon, Color iconBg, Color iconColor, String title, String subtitle) {
    return Column(
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppTheme.bottleGreen,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AppTheme.walnutBrown.withValues(alpha: 0.75),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Divider(height: 1),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _fieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: TextStyle(
          color: AppTheme.walnutBrown.withValues(alpha: 0.75),
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({String? hint}) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: AppTheme.boneLight.withValues(alpha: 0.6),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppTheme.walnutBrown.withValues(alpha: 0.12)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppTheme.walnutBrown.withValues(alpha: 0.12)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppTheme.emerald, width: 1.6),
      ),
    );
  }

  Widget _buildStep1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(
          Icons.location_on_outlined,
          Colors.blue.withValues(alpha: 0.1),
          Colors.blue,
          'Location & Language',
          'Tell us where your farm is located',
        ),
        _fieldLabel('FARMER NAME'),
        TextField(
          controller: _nameCtrl,
          decoration: _inputDecoration(hint: 'e.g. Ramesh Patil'),
        ),
        const SizedBox(height: 14),
        _fieldLabel('PREFERRED LANGUAGE'),
        DropdownButtonFormField<String>(
          initialValue: _language,
          decoration: _inputDecoration(),
          items: const [
            DropdownMenuItem(value: 'Marathi', child: Text('मराठी (Marathi)')),
            DropdownMenuItem(value: 'Hindi', child: Text('हिन्दी (Hindi)')),
            DropdownMenuItem(value: 'English', child: Text('English')),
          ],
          onChanged: (val) {
            if (val != null) {
              setState(() => _language = val);
              final code = switch (val) {
                'Hindi' => 'hi',
                'Marathi' => 'mr',
                _ => 'en',
              };
              context.read<AuthController>().setLocale(code);
            }
          },
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('STATE'),
                  TextField(controller: _stateCtrl, decoration: _inputDecoration()),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('DISTRICT'),
                  TextField(controller: _districtCtrl, decoration: _inputDecoration()),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _fieldLabel('TALUKA / SUB-DISTRICT'),
        TextField(controller: _talukaCtrl, decoration: _inputDecoration()),
        const SizedBox(height: 14),
        _fieldLabel('VILLAGE'),
        TextField(
          controller: _villageCtrl,
          decoration: _inputDecoration(hint: 'e.g. Lasalgaon'),
        ),
      ],
    );
  }

  Widget _buildStep2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(
          Icons.agriculture_outlined,
          AppTheme.emerald.withValues(alpha: 0.1),
          AppTheme.emerald,
          'Farm details',
          'Soil type, water source and primary targets',
        ),
        _fieldLabel('FARM SIZE (ACRES)'),
        TextField(
          controller: _farmSizeCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: _inputDecoration(hint: '2.0'),
        ),
        const SizedBox(height: 14),
        _fieldLabel('SOIL TYPE'),
        DropdownButtonFormField<String>(
          initialValue: _soilType,
          decoration: _inputDecoration(),
          items: _soilOptions
              .map((opt) => DropdownMenuItem(value: opt, child: Text(opt)))
              .toList(),
          onChanged: (val) {
            if (val != null) setState(() => _soilType = val);
          },
        ),
        const SizedBox(height: 14),
        _fieldLabel('IRRIGATION SETUP'),
        DropdownButtonFormField<String>(
          initialValue: _irrigation,
          decoration: _inputDecoration(),
          items: _irrigationOptions
              .map((opt) => DropdownMenuItem(value: opt, child: Text(opt)))
              .toList(),
          onChanged: (val) {
            if (val != null) setState(() => _irrigation = val);
          },
        ),
        const SizedBox(height: 16),
        _fieldLabel('FARMING GOALS'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _goalOptions.map((goal) {
            final selected = _selectedGoals.contains(goal);
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _toggleGoal(goal),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: selected
                      ? AppTheme.emerald.withValues(alpha: 0.12)
                      : AppTheme.boneLight.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? AppTheme.emerald
                        : AppTheme.walnutBrown.withValues(alpha: 0.14),
                  ),
                ),
                child: Text(
                  goal,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: selected ? AppTheme.emerald : AppTheme.bottleGreen,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildStep3() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(
          Icons.calendar_today_outlined,
          AppTheme.tangerine.withValues(alpha: 0.15),
          AppTheme.amberGlow,
          'Current Crop Track (Optional)',
          'Configure your active crop to activate trackers immediately',
        ),
        if (_loadingCrops)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          _fieldLabel('ACTIVE CROP'),
          DropdownButtonFormField<String>(
            initialValue: _currentCropId,
            decoration: _inputDecoration(),
            items: [
              const DropdownMenuItem(
                value: '',
                child: Text('-- No Active Crop (Decide Later) --'),
              ),
              ..._crops.map((c) {
                final id = (c['id'] ?? '').toString();
                final name = (c['crop_name'] ?? '').toString();
                final season = (c['season'] ?? '').toString();
                return DropdownMenuItem(
                  value: id,
                  child: Text(season.isNotEmpty ? '$name ($season)' : name),
                );
              }),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _currentCropId = val);
            },
          ),
          if (_currentCropId.isNotEmpty) ...[
            const SizedBox(height: 14),
            _fieldLabel('GROWTH STAGE'),
            DropdownButtonFormField<String>(
              initialValue: _growthStage,
              decoration: _inputDecoration(),
              items: _growthStages
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _growthStage = val);
              },
            ),
            const SizedBox(height: 14),
            _fieldLabel('SOWING DATE'),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _pickDate(isSowing: true),
              child: InputDecorator(
                decoration: _inputDecoration(),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _displayDate(_sowingDate),
                      style: TextStyle(
                        color: _sowingDate == null
                            ? AppTheme.walnutBrown.withValues(alpha: 0.6)
                            : AppTheme.bottleGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Icon(Icons.calendar_today, size: 16, color: AppTheme.walnutBrown),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            _fieldLabel('EXPECTED HARVEST DATE'),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _pickDate(isSowing: false),
              child: InputDecorator(
                decoration: _inputDecoration(),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _displayDate(_expectedHarvest),
                      style: TextStyle(
                        color: _expectedHarvest == null
                            ? AppTheme.walnutBrown.withValues(alpha: 0.6)
                            : AppTheme.bottleGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Icon(Icons.calendar_today, size: 16, color: AppTheme.walnutBrown),
                  ],
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}
