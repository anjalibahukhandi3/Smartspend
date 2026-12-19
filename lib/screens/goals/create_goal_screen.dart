import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../models/goal.dart';
import '../../providers/goal_provider.dart';

class CreateGoalScreen extends StatefulWidget {
  const CreateGoalScreen({super.key});

  @override
  State<CreateGoalScreen> createState() => _CreateGoalScreenState();
}

class _CreateGoalScreenState extends State<CreateGoalScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _targetCtrl = TextEditingController();
  final _monthlyCtrl = TextEditingController();
  DateTime _targetDate = DateTime.now().add(const Duration(days: 365));
  String _frequency = 'monthly';
  IconData _icon = Icons.savings_rounded;
  bool _saving = false;

  static const _icons = [
    Icons.laptop_mac_rounded,
    Icons.flight_takeoff_rounded,
    Icons.health_and_safety_rounded,
    Icons.smartphone_rounded,
    Icons.savings_rounded,
    Icons.school_rounded,
    Icons.directions_car_rounded,
    Icons.home_rounded,
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    _monthlyCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _targetDate,
      firstDate: DateTime.now().add(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (d != null) {
      setState(() => _targetDate = d);
      _calculateSaving();
    }
  }

  void _calculateSaving() {
    final target = double.tryParse(_targetCtrl.text.trim());
    if (target == null || target <= 0) {
      _monthlyCtrl.clear();
      return;
    }
    _monthlyCtrl.text = _amountForFrequency(
      _frequency,
      target,
    ).toStringAsFixed(2);
  }

  double _amountForFrequency(String frequency, [double? targetAmount]) {
    final target = targetAmount ?? double.tryParse(_targetCtrl.text.trim());
    if (target == null || target <= 0) return 0;
    final targetDay = DateTime(
      _targetDate.year,
      _targetDate.month,
      _targetDate.day,
    );
    final today = DateTime.now();
    final days = targetDay
        .difference(DateTime(today.year, today.month, today.day))
        .inDays
        .clamp(1, 365 * 5);
    final periods = switch (frequency) {
      'daily' => days,
      'weekly' => (days / 7).ceil(),
      _ => (days / 30.4375).ceil(),
    };
    return target / periods;
  }

  double _monthlyEquivalent(double amount) => switch (_frequency) {
    'daily' => amount * 30.4375,
    'weekly' => amount * 4.345,
    _ => amount,
  };

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await Future.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    final g = Goal(
      id: 'g${DateTime.now().millisecondsSinceEpoch}',
      name: _nameCtrl.text.trim(),
      icon: _icon,
      targetAmount: double.parse(_targetCtrl.text.trim()),
      savedAmount: 0,
      monthlySaving: _monthlyEquivalent(double.parse(_monthlyCtrl.text.trim())),
      savingFrequency: _frequency,
      targetDate: _targetDate,
    );
    context.read<GoalProvider>().addGoal(g);
    setState(() => _saving = false);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text(AppStrings.goalCreated)));
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.createGoal),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                AppTextField(
                  label: 'Goal Name',
                  controller: _nameCtrl,
                  hint: 'e.g. New Laptop',
                  validator: Validators.required,
                  prefix: const Icon(Icons.flag_outlined, size: 20),
                ),
                const SizedBox(height: 16),
                _AmountField(
                  label: AppStrings.targetAmount,
                  controller: _targetCtrl,
                  onChanged: (_) => _calculateSaving(),
                ),
                const SizedBox(height: 16),
                _dateRow(context),
                const SizedBox(height: 16),
                _schedulePicker(),
                const SizedBox(height: 12),
                _AmountField(
                  label:
                      '${_frequency[0].toUpperCase()}${_frequency.substring(1)} saving amount',
                  controller: _monthlyCtrl,
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 6),
                  child: Text(
                    'Calculated from your target amount and date. You can adjust it.',
                    style: TextStyles.caption(context),
                  ),
                ),
                const SizedBox(height: 16),
                _iconPicker(),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: AppStrings.createGoal,
                  icon: Icons.check_rounded,
                  loading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _schedulePicker() {
    const schedules = [
      ('daily', 'Daily'),
      ('weekly', 'Weekly'),
      ('monthly', 'Monthly'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Choose your saving schedule', style: TextStyles.label(context)),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final schedule in schedules) ...[
              if (schedule != schedules.first) const SizedBox(width: 8),
              Expanded(
                child: _ScheduleOption(
                  label: schedule.$2,
                  amount: _amountForFrequency(schedule.$1),
                  selected: _frequency == schedule.$1,
                  onTap: () {
                    setState(() => _frequency = schedule.$1);
                    _calculateSaving();
                  },
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _iconPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text('Icon', style: TextStyles.label(context)),
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: _icons.map((ic) {
            final sel = _icon == ic;
            return GestureDetector(
              onTap: () => setState(() => _icon = ic),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: sel
                      ? AppColors.primaryIndigo
                      : AppColorsOf.card(context),
                  border: Border.all(
                    color: sel
                        ? AppColors.primaryIndigo
                        : AppColorsOf.border(context),
                    width: sel ? 1.4 : 1,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(
                  ic,
                  color: sel
                      ? Colors.white
                      : AppColorsOf.secondaryText(context),
                  size: 20,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _dateRow(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(AppStrings.targetDate, style: TextStyles.label(context)),
        ),
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _pickDate,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColorsOf.card(context),
                border: Border.all(color: AppColorsOf.border(context)),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.event_rounded,
                    color: AppColors.blue,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    Formatters.date(_targetDate),
                    style: TextStyles.body(context, weight: FontWeight.w600),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.blue,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AmountField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  const _AmountField({
    required this.label,
    required this.controller,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(label, style: TextStyles.label(context)),
        ),
        TextFormField(
          controller: controller,
          onChanged: onChanged,
          validator: Validators.amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
          ],
          style: TextStyles.money(context, size: 20),
          decoration: InputDecoration(
            prefixText: '${Formatters.currencySymbol} ',
            prefixStyle: TextStyles.money(
              context,
              size: 20,
              color: AppColorsOf.secondaryText(context),
            ),
            hintText: '0',
          ),
        ),
      ],
    );
  }
}

class _ScheduleOption extends StatelessWidget {
  final String label;
  final double amount;
  final bool selected;
  final VoidCallback onTap;

  const _ScheduleOption({
    required this.label,
    required this.amount,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.blue : AppColorsOf.border(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 82),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.chartBlue.withValues(alpha: 0.16)
                : AppColorsOf.card(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color, width: selected ? 1.6 : 1),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyles.caption(
                  context,
                  weight: FontWeight.w700,
                ).copyWith(color: selected ? AppColors.blue : null),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  amount > 0 ? Formatters.money(amount) : '—',
                  maxLines: 1,
                  style: TextStyles.caption(context, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
