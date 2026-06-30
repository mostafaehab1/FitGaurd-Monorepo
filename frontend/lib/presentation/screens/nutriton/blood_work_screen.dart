import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class BloodWorkScreen extends StatefulWidget {
  const BloodWorkScreen({super.key});

  @override
  State<BloodWorkScreen> createState() => _BloodWorkScreenState();
}

class _BloodWorkScreenState extends State<BloodWorkScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _loading = true;
  bool _saving = false;

  final _controllers = <String, TextEditingController>{};
  DateTime? _testedAt;

  static const _fields = <_FieldSpec>[
    _FieldSpec(
      key: 'hemoglobin',
      label: 'Hemoglobin',
      unit: 'g/dL',
      hint: '13.5 – 17.5 (M) / 12 – 16 (F)',
      icon: Icons.bloodtype_outlined,
    ),
    _FieldSpec(
      key: 'ferritin',
      label: 'Ferritin',
      unit: 'ng/mL',
      hint: '20 – 500 (M) / 20 – 200 (F)',
      icon: Icons.inventory_2_outlined,
    ),
    _FieldSpec(
      key: 'vitaminD',
      label: 'Vitamin D',
      unit: 'ng/mL',
      hint: 'Normal: 30 – 100',
      icon: Icons.wb_sunny_outlined,
    ),
    _FieldSpec(
      key: 'vitaminB12',
      label: 'Vitamin B12',
      unit: 'pg/mL',
      hint: 'Normal: 200 – 900',
      icon: Icons.medication_outlined,
    ),
    _FieldSpec(
      key: 'fastingGlucose',
      label: 'Fasting glucose',
      unit: 'mg/dL',
      hint: 'Normal: 70 – 100',
      icon: Icons.monitor_heart_outlined,
    ),
    _FieldSpec(
      key: 'totalCholesterol',
      label: 'Total cholesterol',
      unit: 'mg/dL',
      hint: 'Desirable: < 200',
      icon: Icons.favorite_outline,
    ),
    _FieldSpec(
      key: 'ldl',
      label: 'LDL cholesterol',
      unit: 'mg/dL',
      hint: 'Optimal: < 100',
      icon: Icons.arrow_downward_rounded,
    ),
    _FieldSpec(
      key: 'hdl',
      label: 'HDL cholesterol',
      unit: 'mg/dL',
      hint: 'Desirable: > 40 (M) / > 50 (F)',
      icon: Icons.arrow_upward_rounded,
    ),
    _FieldSpec(
      key: 'calcium',
      label: 'Calcium',
      unit: 'mg/dL',
      hint: 'Normal: 8.5 – 10.5',
      icon: Icons.health_and_safety_outlined,
    ),
    _FieldSpec(
      key: 'magnesium',
      label: 'Magnesium',
      unit: 'mg/dL',
      hint: 'Normal: 1.7 – 2.2',
      icon: Icons.bolt_outlined,
    ),
  ];

  @override
  void initState() {
    super.initState();
    for (final f in _fields) {
      _controllers[f.key] = TextEditingController();
    }
    _loadExisting();
  }

  Future<void> _loadExisting() async {
    try {
      final data = await FitGuardRepository.instance.getBloodWork();
      for (final f in _fields) {
        final val = data[f.key];
        if (val != null) _controllers[f.key]!.text = '$val';
      }
      final raw = data['testedAt'];
      if (raw is String && raw.isNotEmpty) {
        _testedAt = DateTime.tryParse(raw);
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _testedAt ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) setState(() => _testedAt = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final values = <String, dynamic>{};
      for (final f in _fields) {
        final text = _controllers[f.key]!.text.trim();
        values[f.key] = text.isEmpty ? null : double.tryParse(text);
      }
      if (_testedAt != null) {
        values['testedAt'] = _testedAt!.toIso8601String();
      }
      final regenerated =
          await FitGuardRepository.instance.updateBloodWork(values);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            regenerated
                ? 'Blood work saved. Your nutrition plan has been updated.'
                : 'Blood work saved.',
          ),
        ),
      );
      Navigator.pop(context, regenerated);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Could not save. Please try again.'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      title: const Text('Blood work'),
      actions: [
        TextButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.info.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: AppColors.info,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Enter your lab results to get a nutrition plan '
                          'tailored to your blood work. Leave blank any test '
                          'you haven\'t done.',
                          style: TextStyle(
                            color: AppColors.info,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _testedAt != null
                                ? 'Tested on ${_testedAt!.day}/${_testedAt!.month}/${_testedAt!.year}'
                                : 'When were these tests taken?',
                            style: TextStyle(
                              color: _testedAt != null
                                  ? AppColors.textPrimary
                                  : AppColors.textTertiary,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: AppColors.textTertiary,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                for (final f in _fields) ...[
                  const SizedBox(height: 8),
                  _LabField(
                    spec: f,
                    controller: _controllers[f.key]!,
                  ),
                ],
              ],
            ),
          ),
  );
}

class _LabField extends StatelessWidget {
  final _FieldSpec spec;
  final TextEditingController controller;
  const _LabField({required this.spec, required this.controller});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Icon(spec.icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                spec.label,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              Text(
                spec.hint,
                style: const TextStyle(
                  color: AppColors.textTertiary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        // Number entry. The unit lives in its own column to the right so a
        // 3-digit value and a 5-char unit (e.g. "mg/dL") can never collide.
        SizedBox(
          width: 64,
          child: TextFormField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
            ],
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 10,
              ),
              hintText: '—',
              hintStyle: const TextStyle(color: AppColors.textTertiary),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return null;
              final n = double.tryParse(v.trim());
              if (n == null || n < 0) return 'Invalid';
              return null;
            },
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 44,
          child: Text(
            spec.unit,
            maxLines: 1,
            overflow: TextOverflow.visible,
            softWrap: false,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}

class _FieldSpec {
  final String key;
  final String label;
  final String unit;
  final String hint;
  final IconData icon;
  const _FieldSpec({
    required this.key,
    required this.label,
    required this.unit,
    required this.hint,
    required this.icon,
  });
}
