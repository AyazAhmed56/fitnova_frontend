import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import '../utils/pdf_report.dart';

import '../navigation/main_tab.dart';
import '../theme/app_background.dart';
import '../theme/app_theme.dart';
import '../widgets/design.dart';
import '../widgets/tracker.dart';
import 'analytics.dart';
import 'diet_tab.dart';
import 'overall_tab.dart';
import 'repository.dart';
import 'workout_tab.dart';

/// Position of this screen in the bottom navigation.
const progressTabIndex = 4;

const _ranges = {
  '7 days': 7,
  '30 days': 30,
  '3 months': 91,
  '6 months': 183,
  '1 year': 365,
};

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  String _range = '7 days';
  Period? _custom;
  ProgressData? _data;
  Object? _error;
  bool _loading = false;
  int _request = 0;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    mainTab.addListener(_onTab);
    ProgressRepository.revision.addListener(_onChange);
    _onTab();
  }

  @override
  void dispose() {
    mainTab.removeListener(_onTab);
    ProgressRepository.revision.removeListener(_onChange);
    super.dispose();
  }

  /// Something was logged elsewhere. Nothing to do if never opened.
  void _onChange() {
    if (_data != null || mainTab.value == progressTabIndex) _load();
  }

  /// Loads only when the tab is opened, so the app does not start slower.
  void _onTab() {
    if (mainTab.value == progressTabIndex) _load();
  }

  Period get _period => _range == 'Custom' && _custom != null
      ? _custom!
      : Period.last(_ranges[_range] ?? 7, DateTime.now());

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ProgressRepository.instance.load(_period);
      if (!mounted || request != _request) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      debugPrint('Progress load failed: $e');
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _pick(String range) async {
    if (range == 'Custom') {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(now.year - 3),
        lastDate: now,
      );
      if (picked == null) return;
      _custom = Period(picked.start, picked.end);
    }
    _range = range;
    _data = null;
    _load();
  }

  Future<void> _download() async {
    final data = _data;
    if (data == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final name = 'FitNova-progress-${dayKey(data.period.end)}.pdf';
      await Printing.sharePdf(
        bytes: await buildProgressPdf(data),
        filename: name,
      );
    } catch (e) {
      debugPrint('Report export failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not create the PDF report.')),
        );
      }
    }
    if (mounted) setState(() => _exporting = false);
  }

  @override
  Widget build(BuildContext context) {
    final format = DateFormat('d MMM');
    return AppBackground.main(
      child: DefaultTabController(
        length: 3,
        // The bottom navigation belongs to the main screen around this one.
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            titleSpacing: 16,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Progress'),
                Text(
                  '${format.format(_period.start)} – ${format.format(_period.end)}',
                  style: mutedStyle,
                ),
              ],
            ),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Choose period',
                onSelected: _pick,
                itemBuilder: (_) => [
                  for (final range in [..._ranges.keys, 'Custom'])
                    CheckedPopupMenuItem(
                      value: range,
                      checked: range == _range,
                      child: Text(range),
                    ),
                ],
                child: Chip(
                  avatar: const Icon(Icons.calendar_month, size: 16),
                  label: Text(_range, style: const TextStyle(fontSize: 12)),
                ),
              ),
              IconButton(
                tooltip: 'Download PDF report',
                onPressed: _data == null || _exporting ? null : _download,
                icon: _exporting
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_rounded),
              ),
            ],
            bottom: const TabBar(
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.muted,
              indicatorColor: AppColors.primary,
              tabs: [
                Tab(text: 'OVERALL'),
                Tab(text: 'DIET'),
                Tab(text: 'WORKOUT'),
              ],
            ),
          ),
          body: Column(
            children: [
              if (_loading && _data != null)
                const LinearProgressIndicator(minHeight: 2),
              Expanded(child: _body()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    final data = _data;
    if (_error is MigrationNeeded) {
      return _message(
        Icons.storage_outlined,
        'Progress tracking is not set up yet',
        'The progress tables are missing from the database. Run '
            'supabase/migrations/001_progress_tracking.sql, then try again.',
      );
    }
    if (data == null) {
      return _error == null
          ? const _Skeleton()
          : _message(
              Icons.cloud_off_outlined,
              'Could not load your progress',
              'Check your connection and try again.',
            );
    }

    return TabBarView(
      children: [
        OverallTab(data, onRefresh: _load),
        DietTab(data, onRefresh: _load),
        WorkoutTab(data, onRefresh: _load),
      ],
    );
  }

  Widget _message(IconData icon, String title, String text) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: SoftCard(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 40, color: AppColors.primary),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(text, textAlign: TextAlign.center, style: mutedStyle),
              const SizedBox(height: 14),
              FilledButton(onPressed: _load, child: const Text('Try again')),
            ],
          ),
        ),
      ),
    );
  }
}

/// Grey blocks shown while the first load runs.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.4, end: 1),
      duration: const Duration(milliseconds: 900),
      builder: (context, opacity, _) => Opacity(
        opacity: opacity,
        child: ListView(
          padding: const EdgeInsets.all(16),
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final height in [130.0, 90.0, 170.0, 170.0])
              Container(
                height: height,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.tint,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
