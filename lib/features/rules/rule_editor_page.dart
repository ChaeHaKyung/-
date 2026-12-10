import 'package:material_ui/material_ui.dart';

import '../../app_palette.dart';
import '../../core/rules/automation_rule.dart';

class RuleEditorPage extends StatefulWidget {
  const RuleEditorPage({super.key, this.initialRule});

  final AutomationRule? initialRule;

  @override
  State<RuleEditorPage> createState() => _RuleEditorPageState();
}

class _RuleEditorPageState extends State<RuleEditorPage> {
  late final TextEditingController _nameController;
  late List<int> _markerIds;
  late ConditionJoin _join;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.initialRule?.name ?? '',
    );
    _markerIds =
        widget.initialRule?.conditions
            .map((condition) => condition.markerId)
            .toList() ??
        [0];
    _join = widget.initialRule?.join ?? ConditionJoin.all;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _addCondition() {
    setState(() {
      final nextId = _markerIds.isEmpty
          ? 0
          : _markerIds.reduce((a, b) => a > b ? a : b) + 1;
      _markerIds.add(nextId);
    });
  }

  Future<void> _editMarkerId(int index) async {
    final newId = await showDialog<int>(
      context: context,
      builder: (context) => _MarkerIdDialog(initialId: _markerIds[index]),
    );
    if (newId == null || !mounted) return;
    setState(() => _markerIds[index] = newId);
  }

  void _saveRule() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('규칙 이름을 입력해 주세요.')));
      return;
    }

    final rule = AutomationRule(
      id:
          widget.initialRule?.id ??
          'rule-${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      conditions: _markerIds
          .map((markerId) => RuleCondition.markerVisible(markerId))
          .toList(),
      actions: [const RuleAction.recordEvent()],
      join: _join,
      enabled: widget.initialRule?.enabled ?? true,
    );
    Navigator.pop(context, rule);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 52,
        leading: Navigator.of(context).canPop()
            ? IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                tooltip: '뒤로',
              )
            : null,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                children: [
                  Text(
                    widget.initialRule == null ? '새 규칙' : '규칙 편집',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    '규칙 이름',
                    style: TextStyle(fontSize: 15, color: AppPalette.muted),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nameController,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      hintText: '예: 공구가 돌아오면',
                      hintStyle: const TextStyle(color: AppPalette.muted),
                      filled: true,
                      fillColor: AppPalette.surface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 18,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),
                  _SectionHeader(title: '조건', onAdd: _addCondition),
                  const SizedBox(height: 12),
                  for (var index = 0; index < _markerIds.length; index++) ...[
                    _ConditionTile(
                      number: index + 1,
                      markerId: _markerIds[index],
                      onTap: () => _editMarkerId(index),
                      onRemove: _markerIds.length == 1
                          ? null
                          : () => setState(() => _markerIds.removeAt(index)),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (_markerIds.length > 1) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        _JoinChoice(
                          label: '모두 만족',
                          selected: _join == ConditionJoin.all,
                          onTap: () =>
                              setState(() => _join = ConditionJoin.all),
                        ),
                        const SizedBox(width: 8),
                        _JoinChoice(
                          label: '하나라도',
                          selected: _join == ConditionJoin.any,
                          onTap: () =>
                              setState(() => _join = ConditionJoin.any),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 36),
                  const Text(
                    '실행',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 20,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.surface,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Text(
                      '이벤트 기록',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: FilledButton(
                onPressed: _saveRule,
                child: const Text('규칙 저장'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.onAdd});

  final String title;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: AppPalette.ink,
            ),
          ),
        ),
        TextButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('조건 추가'),
          style: TextButton.styleFrom(foregroundColor: AppPalette.blue),
        ),
      ],
    );
  }
}

class _ConditionTile extends StatelessWidget {
  const _ConditionTile({
    required this.number,
    required this.markerId,
    required this.onTap,
    required this.onRemove,
  });

  final int number;
  final int markerId;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppPalette.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppPalette.paleBlue,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$number',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppPalette.blue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '마커 $markerId',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      '화면에 보임',
                      style: TextStyle(fontSize: 14, color: AppPalette.muted),
                    ),
                  ],
                ),
              ),
              if (onRemove != null)
                IconButton(
                  onPressed: onRemove,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  tooltip: '조건 삭제',
                  color: AppPalette.muted,
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppPalette.muted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JoinChoice extends StatelessWidget {
  const _JoinChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppPalette.paleBlue : AppPalette.surface,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppPalette.blue : AppPalette.muted,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}

// 다이얼로그가 닫힌 뒤 입력 컨트롤러도 함께 해제되도록 수명을 맞춘다.
class _MarkerIdDialog extends StatefulWidget {
  const _MarkerIdDialog({required this.initialId});

  final int initialId;

  @override
  State<_MarkerIdDialog> createState() => _MarkerIdDialogState();
}

class _MarkerIdDialogState extends State<_MarkerIdDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.initialId}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('마커 ID'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          hintText: '0부터 49까지',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        TextButton(
          onPressed: () {
            final value = int.tryParse(_controller.text.trim());
            if (value == null || value < 0 || value > 49) return;
            Navigator.pop(context, value);
          },
          child: const Text('적용'),
        ),
      ],
    );
  }
}
