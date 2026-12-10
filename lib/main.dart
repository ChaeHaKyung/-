import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';
import 'core/rules/automation_rule.dart';
import 'core/rules/rule_descriptions.dart';
import 'core/rules/rule_store.dart';
import 'features/rules/rule_editor_page.dart';
import 'features/history/event_history_page.dart';
import 'features/markers/marker_generator_page.dart';
import 'features/scanner/scanner_page.dart';
import 'features/scanner/network_camera_pages.dart';

void main() => runApp(const PhysicalTriggerApp());

class PhysicalTriggerApp extends StatelessWidget {
  const PhysicalTriggerApp({super.key, this.ruleStore});

  final RuleStore? ruleStore;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Physical Trigger',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppPalette.blue,
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: AppPalette.ink,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppPalette.blue,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      home: RulesPage(store: ruleStore),
    );
  }
}

class RulesPage extends StatefulWidget {
  const RulesPage({super.key, this.store});

  final RuleStore? store;

  @override
  State<RulesPage> createState() => _RulesPageState();
}

class _RulesPageState extends State<RulesPage> {
  late final RuleStore _store = widget.store ?? PreferencesRuleStore();
  bool _loading = true;
  // 첫 실행에서 편집 흐름을 살펴볼 수 있는 예시 규칙입니다.
  List<AutomationRule> _rules = [
    AutomationRule(
      id: 'sample-0',
      name: '마커가 보이면 기록',
      conditions: [const RuleCondition.markerVisible(0)],
      actions: [const RuleAction.recordEvent()],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadRules();
  }

  Future<void> _loadRules() async {
    try {
      final saved = await _store.load();
      if (!mounted) return;
      setState(() {
        if (saved != null) _rules = saved;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showStorageError();
    }
  }

  Future<void> _saveRules() async {
    try {
      await _store.save(_rules);
    } catch (_) {
      if (mounted) _showStorageError();
    }
  }

  void _showStorageError() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('규칙 저장소를 열 수 없습니다. 다시 시도해 주세요.')),
    );
  }

  Future<void> _openEditor([AutomationRule? existing]) async {
    final result = await Navigator.of(context).push<AutomationRule>(
      MaterialPageRoute(builder: (_) => RuleEditorPage(initialRule: existing)),
    );
    if (result == null || !mounted) return;

    setState(() {
      final index = _rules.indexWhere((rule) => rule.id == result.id);
      if (index < 0) {
        _rules.add(result);
      } else {
        _rules[index] = result;
      }
    });
    await _saveRules();
  }

  Future<void> _deleteRule(AutomationRule rule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('자동화 삭제'),
        content: Text('‘${rule.name}’ 자동화를 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // 저장에 실패하면 화면의 규칙도 그대로 남겨 데이터가 어긋나지 않게 한다.
    final remaining = List<AutomationRule>.of(_rules)
      ..removeWhere((item) => item.id == rule.id);
    try {
      await _store.save(remaining);
      if (!mounted) return;
      setState(() => _rules = remaining);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('자동화를 삭제했습니다.')));
    } catch (_) {
      if (mounted) _showStorageError();
    }
  }

  void _openScanner() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ScannerPage(rules: List.of(_rules))),
    );
  }

  void _setEnabled(AutomationRule rule, bool enabled) {
    final index = _rules.indexWhere((item) => item.id == rule.id);
    if (index < 0) return;
    setState(() {
      _rules[index] = AutomationRule(
        id: rule.id,
        name: rule.name,
        conditionTree: rule.conditionTree,
        actions: rule.actions,
        enabled: enabled,
      );
    });
    _saveRules();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
                children: [
                  const Text(
                    '내 자동화',
                    style: TextStyle(
                      fontSize: 30,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '규칙 ${_rules.length}개',
                    style: const TextStyle(
                      fontSize: 15,
                      color: AppPalette.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '현재 스캔 대기 · 활성화 ${_rules.where((rule) => rule.enabled).length}개',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppPalette.muted,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const EventHistoryPage(),
                        ),
                      ),
                      icon: const Icon(Icons.history_rounded, size: 19),
                      label: const Text('실행 기록 보기'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_loading)
                    const Center(child: CircularProgressIndicator())
                  else if (_rules.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 52),
                      child: Center(
                        child: Text(
                          '아직 자동화가 없어요\n아래에서 첫 규칙을 만들어 보세요',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppPalette.muted,
                            height: 1.6,
                          ),
                        ),
                      ),
                    )
                  else
                    for (final rule in _rules) ...[
                      _RuleCard(
                        rule: rule,
                        onTap: () => _openEditor(rule),
                        onDelete: () => _deleteRule(rule),
                        onEnabledChanged: (value) => _setEnabled(rule, value),
                      ),
                      const SizedBox(height: 12),
                    ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const MarkerGeneratorPage(),
                  ),
                ),
                icon: const Icon(Icons.grid_on_rounded),
                label: const Text('마커 만들기'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: OutlinedButton.icon(
                onPressed: _loading
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              NetworkCameraSetupPage(rules: List.of(_rules)),
                        ),
                      ),
                icon: const Icon(Icons.videocam_outlined),
                label: const Text('다른 카메라 연결'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: OutlinedButton.icon(
                onPressed: _loading ? null : _openScanner,
                icon: const Icon(Icons.center_focus_strong_rounded),
                label: const Text('마커 스캔'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: FilledButton.icon(
                onPressed: _loading ? null : () => _openEditor(),
                icon: const Icon(Icons.add_rounded, size: 21),
                label: const Text('새 규칙 만들기'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({
    required this.rule,
    required this.onTap,
    required this.onDelete,
    required this.onEnabledChanged,
  });

  final AutomationRule rule;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final ValueChanged<bool> onEnabledChanged;

  @override
  Widget build(BuildContext context) {
    final conditionText = describeGroup(rule.conditionTree);
    final actionText = rule.actions
        .map((action) => actionLabel(action.kind))
        .join(' · ');

    return Material(
      color: AppPalette.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: rule.enabled ? AppPalette.blue : AppPalette.muted,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      rule.name,
                      style: const TextStyle(
                        fontSize: 18,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: '자동화 메뉴',
                    icon: const Icon(
                      Icons.more_horiz_rounded,
                      color: AppPalette.muted,
                    ),
                    onSelected: (value) {
                      if (value == 'delete') onDelete();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'delete', child: Text('삭제')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 20),
                child: Text(
                  rule.enabled ? '스캔 대기' : '꺼짐',
                  style: TextStyle(
                    color: rule.enabled ? AppPalette.blue : AppPalette.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(left: 20),
                child: Text(
                  conditionText,
                  style: const TextStyle(fontSize: 14, color: AppPalette.muted),
                ),
              ),
              const SizedBox(height: 18),
              const Divider(height: 1, color: AppPalette.border),
              const SizedBox(height: 9),
              Row(
                children: [
                  const Icon(
                    Icons.subject_rounded,
                    size: 18,
                    color: AppPalette.muted,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      actionText,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                  Switch.adaptive(
                    value: rule.enabled,
                    onChanged: onEnabledChanged,
                    activeTrackColor: AppPalette.blue,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
