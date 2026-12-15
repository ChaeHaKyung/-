import 'package:material_ui/material_ui.dart';

import '../../app_palette.dart';
import '../../core/rules/automation_rule.dart';
import '../../core/rules/rule_descriptions.dart';
import 'region_picker_page.dart';

class RuleEditorPage extends StatefulWidget {
  const RuleEditorPage({super.key, this.initialRule});

  final AutomationRule? initialRule;

  @override
  State<RuleEditorPage> createState() => _RuleEditorPageState();
}

class _RuleEditorPageState extends State<RuleEditorPage> {
  late final TextEditingController _nameController;
  late ConditionGroup _root;
  late List<RuleAction> _actions;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.initialRule?.name ?? '',
    );
    _root =
        widget.initialRule?.conditionTree ??
        ConditionGroup(children: [const RuleCondition.markerVisible(0)]);
    _actions = List.of(
      widget.initialRule?.actions ?? [const RuleAction.recordEvent()],
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  // 그룹 경로만 갱신해 나머지 조건 트리는 그대로 보존한다.
  ConditionGroup _updateGroup(
    ConditionGroup current,
    List<int> path,
    ConditionGroup Function(ConditionGroup) update,
  ) {
    if (path.isEmpty) return update(current);
    final index = path.first;
    final children = List<ConditionNode>.of(current.children);
    children[index] = _updateGroup(
      children[index] as ConditionGroup,
      path.sublist(1),
      update,
    );
    return current.copyWith(children: children);
  }

  void _changeGroup(
    List<int> path,
    ConditionGroup Function(ConditionGroup) edit,
  ) {
    setState(() => _root = _updateGroup(_root, path, edit));
  }

  Future<void> _addCondition(List<int> groupPath) async {
    final condition = await showDialog<RuleCondition>(
      context: context,
      builder: (_) => const _ConditionEditorDialog(),
    );
    if (condition == null || !mounted) return;
    _changeGroup(
      groupPath,
      (group) => group.copyWith(children: [...group.children, condition]),
    );
  }

  Future<void> _editCondition(
    List<int> groupPath,
    int index,
    RuleCondition old,
  ) async {
    final condition = await showDialog<RuleCondition>(
      context: context,
      builder: (_) => _ConditionEditorDialog(initial: old),
    );
    if (condition == null || !mounted) return;
    _changeGroup(groupPath, (group) {
      final children = List<ConditionNode>.of(group.children);
      children[index] = condition;
      return group.copyWith(children: children);
    });
  }

  void _addGroup(List<int> parentPath) {
    _changeGroup(
      parentPath,
      (group) => group.copyWith(
        children: [
          ...group.children,
          ConditionGroup(children: [const RuleCondition.markerVisible(0)]),
        ],
      ),
    );
  }

  Future<void> _ungroup(List<int> path) async {
    final keepConditions = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('그룹 해제'),
        content: const Text(
          '그룹 안의 조건은 남기고 부모 그룹으로 옮깁니다. '
          '이후에는 부모 그룹의 모두/하나라도 방식으로 평가됩니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('그룹 해제'),
          ),
        ],
      ),
    );
    if (keepConditions != true || !mounted) return;
    final parentPath = path.sublist(0, path.length - 1);
    final index = path.last;
    // 그룹 껍질만 없애고 하위 조건의 순서는 유지한다.
    _changeGroup(parentPath, (parent) {
      final nested = parent.children[index] as ConditionGroup;
      final children = List<ConditionNode>.of(parent.children)
        ..removeAt(index)
        ..insertAll(index, nested.children);
      return parent.copyWith(children: children);
    });
  }

  void _removeNode(List<int> groupPath, int index) {
    _changeGroup(groupPath, (group) {
      final children = List<ConditionNode>.of(group.children)..removeAt(index);
      return group.copyWith(children: children);
    });
  }

  void _addAction(ActionKind kind) async {
    RuleAction? action;
    switch (kind) {
      case ActionKind.recordEvent:
        action = const RuleAction.recordEvent();
      case ActionKind.notification:
        action = await showDialog<RuleAction>(
          context: context,
          builder: (_) => const _NotificationActionDialog(),
        );
      case ActionKind.vibrate:
        action = const RuleAction.vibrate();
    }
    if (action == null || !mounted) return;
    setState(() => _actions.add(action!));
  }

  Future<void> _editAction(int index) async {
    final old = _actions[index];
    if (old.kind != ActionKind.notification) return;
    final updated = await showDialog<RuleAction>(
      context: context,
      builder: (_) => _NotificationActionDialog(initial: old),
    );
    if (updated == null || !mounted) return;
    setState(() => _actions[index] = updated);
  }

  void _saveRule() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('규칙 이름을 입력해 주세요.')));
      return;
    }
    if (_actions.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('실행 동작을 하나 이상 추가해 주세요.')));
      return;
    }
    Navigator.pop(
      context,
      AutomationRule(
        id:
            widget.initialRule?.id ??
            'rule-${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        conditionTree: _root,
        actions: _actions,
        enabled: widget.initialRule?.enabled ?? true,
      ),
    );
  }

  // 부모 그룹에 마지막 조건 하나는 남겨, 빈 그룹 저장을 막는다.
  ConditionGroup _parentGroup(List<int> path) {
    var group = _root;
    for (final index in path.take(path.length - 1)) {
      group = group.children[index] as ConditionGroup;
    }
    return group;
  }

  Widget _groupCard(ConditionGroup group, List<int> path, int depth) {
    return Container(
      margin: EdgeInsets.only(left: depth == 0 ? 0 : 14, bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: depth == 0 ? AppPalette.surface : Colors.white,
        border: Border.all(color: AppPalette.border),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_tree_outlined,
                color: AppPalette.blue,
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  depth == 0 ? '조건 그룹' : '하위 그룹',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppPalette.ink,
                  ),
                ),
              ),
              if (depth > 0)
                TextButton(
                  onPressed: () => _ungroup(path),
                  child: const Text('그룹 해제'),
                ),
              if (depth > 0 &&
                  path.isNotEmpty &&
                  _parentGroup(path).children.length > 1)
                IconButton(
                  onPressed: () =>
                      _removeNode(path.sublist(0, path.length - 1), path.last),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  tooltip: '그룹 삭제',
                ),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<ConditionJoin>(
            segments: const [
              ButtonSegment(value: ConditionJoin.all, label: Text('모두 충족')),
              ButtonSegment(value: ConditionJoin.any, label: Text('하나라도 충족')),
            ],
            selected: {group.join},
            onSelectionChanged: (value) => _changeGroup(
              path,
              (current) => current.copyWith(join: value.first),
            ),
          ),
          const SizedBox(height: 14),
          for (var index = 0; index < group.children.length; index++) ...[
            if (group.children[index] case final RuleCondition condition)
              _conditionTile(condition, path, index, group.children.length > 1)
            else if (group.children[index] case final ConditionGroup nested)
              _groupCard(nested, [...path, index], depth + 1),
            if (index < group.children.length - 1)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  group.join == ConditionJoin.all ? '그리고' : '또는',
                  style: const TextStyle(color: AppPalette.muted, fontSize: 13),
                ),
              ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              TextButton.icon(
                onPressed: () => _addCondition(path),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('조건 추가'),
              ),
              TextButton.icon(
                onPressed: () => _addGroup(path),
                icon: const Icon(Icons.account_tree_outlined, size: 18),
                label: const Text('그룹 추가'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _conditionTile(
    RuleCondition condition,
    List<int> path,
    int index,
    bool removable,
  ) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => _editCondition(path, index, condition),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
          child: Row(
            children: [
              const Icon(
                Icons.center_focus_strong_rounded,
                color: AppPalette.blue,
                size: 19,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      conditionKindLabel(condition.kind),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppPalette.muted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      describeCondition(condition),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppPalette.ink,
                      ),
                    ),
                  ],
                ),
              ),
              if (removable)
                IconButton(
                  onPressed: () => _removeNode(path, index),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  tooltip: '조건 삭제',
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initialRule == null ? '새 자동화' : '자동화 편집'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
                children: [
                  const Text(
                    '이름',
                    style: TextStyle(color: AppPalette.muted, fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      hintText: '예: 공구가 돌아오면',
                      filled: true,
                      fillColor: AppPalette.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                  const Text(
                    '조건',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '그룹마다 모두 또는 하나라도를 선택하세요.',
                    style: TextStyle(color: AppPalette.muted, fontSize: 14),
                  ),
                  const SizedBox(height: 14),
                  _groupCard(_root, const [], 0),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '실행',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: AppPalette.ink,
                          ),
                        ),
                      ),
                      PopupMenuButton<ActionKind>(
                        tooltip: '실행 추가',
                        onSelected: _addAction,
                        itemBuilder: (_) => ActionKind.values
                            .map(
                              (kind) => PopupMenuItem(
                                value: kind,
                                child: Text(actionLabel(kind)),
                              ),
                            )
                            .toList(),
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Row(
                            children: [
                              Icon(Icons.add_rounded, color: AppPalette.blue),
                              SizedBox(width: 4),
                              Text(
                                '실행 추가',
                                style: TextStyle(color: AppPalette.blue),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '위에서 아래로 순서대로 실행합니다.',
                    style: TextStyle(color: AppPalette.muted, fontSize: 14),
                  ),
                  const SizedBox(height: 14),
                  for (var index = 0; index < _actions.length; index++) ...[
                    _actionTile(index),
                    const SizedBox(height: 8),
                  ],
                  if (_actions.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(14),
                      child: Text(
                        '실행 동작을 추가해 주세요.',
                        style: TextStyle(color: AppPalette.muted),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
              child: FilledButton(
                onPressed: _saveRule,
                child: const Text('자동화 저장'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionTile(int index) {
    final action = _actions[index];
    return Material(
      color: AppPalette.surface,
      borderRadius: BorderRadius.circular(16),
      child: ListTile(
        onTap: () => _editAction(index),
        leading: CircleAvatar(
          backgroundColor: AppPalette.paleBlue,
          child: Icon(
            switch (action.kind) {
              ActionKind.recordEvent => Icons.article_outlined,
              ActionKind.notification => Icons.notifications_none_rounded,
              ActionKind.vibrate => Icons.vibration_rounded,
            },
            color: AppPalette.blue,
            size: 20,
          ),
        ),
        title: Text(
          actionLabel(action.kind),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          describeAction(action),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: PopupMenuButton<String>(
          tooltip: '실행 순서 및 삭제',
          onSelected: (choice) => setState(() {
            if (choice == 'remove') {
              _actions.removeAt(index);
            } else if (choice == 'up' && index > 0) {
              final item = _actions.removeAt(index);
              _actions.insert(index - 1, item);
            } else if (choice == 'down' && index < _actions.length - 1) {
              final item = _actions.removeAt(index);
              _actions.insert(index + 1, item);
            }
          }),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'up', child: Text('위로 이동')),
            PopupMenuItem(value: 'down', child: Text('아래로 이동')),
            PopupMenuItem(value: 'remove', child: Text('삭제')),
          ],
        ),
      ),
    );
  }
}

class _ConditionEditorDialog extends StatefulWidget {
  const _ConditionEditorDialog({this.initial});
  final RuleCondition? initial;

  @override
  State<_ConditionEditorDialog> createState() => _ConditionEditorDialogState();
}

class _ConditionEditorDialogState extends State<_ConditionEditorDialog> {
  late ConditionKind _kind;
  late MarkerZone _zone;
  DrawnRegion? _drawnRegion;
  RegionInput _regionInput = RegionInput.phone;
  late final TextEditingController _marker;
  late final TextEditingController _other;
  late final TextEditingController _threshold;
  late final TextEditingController _duration;
  String? _error;

  @override
  void initState() {
    super.initState();
    final old = widget.initial;
    _kind = old?.kind ?? ConditionKind.markerVisible;
    _zone = old?.zone ?? MarkerZone.center;
    _drawnRegion = old?.drawnRegion;
    _regionInput = old?.regionInput ?? RegionInput.phone;
    _marker = TextEditingController(text: '${old?.markerId ?? 0}');
    _other = TextEditingController(text: '${old?.otherMarkerId ?? 1}');
    _threshold = TextEditingController(
      text: '${old?.threshold == 0 ? 20 : old?.threshold ?? 20}',
    );
    _duration = TextEditingController(
      text: '${old?.durationSeconds == 0 ? 2 : old?.durationSeconds ?? 2}',
    );
  }

  @override
  void dispose() {
    _marker.dispose();
    _other.dispose();
    _threshold.dispose();
    _duration.dispose();
    super.dispose();
  }

  void _apply() {
    final id = int.tryParse(_marker.text.trim());
    final other = int.tryParse(_other.text.trim());
    final threshold = double.tryParse(_threshold.text.trim());
    final duration = int.tryParse(_duration.text.trim());
    if (id == null || id < 0 || id > 49) {
      setState(() => _error = '마커 ID는 0~49 사이여야 합니다.');
      return;
    }
    if (_kind == ConditionKind.markersNear &&
        (other == null || other < 0 || other > 49 || other == id)) {
      setState(() => _error = '다른 마커 ID를 0~49 사이에서 선택해 주세요.');
      return;
    }
    final needsThreshold = {
      ConditionKind.movedBy,
      ConditionKind.rotatedBy,
      ConditionKind.markersNear,
    }.contains(_kind);
    final maxThreshold = _kind == ConditionKind.rotatedBy ? 180 : 100;
    if (needsThreshold &&
        (threshold == null || threshold <= 0 || threshold > maxThreshold)) {
      setState(() => _error = '기준값은 0보다 크고 $maxThreshold 이하여야 합니다.');
      return;
    }
    final needsDuration = {
      ConditionKind.markerDisappeared,
      ConditionKind.visibleFor,
      ConditionKind.inDrawnRegion,
    }.contains(_kind);
    if (needsDuration &&
        (duration == null || duration < 1 || duration > 3600)) {
      setState(() => _error = '지속 시간은 1~3600초 사이여야 합니다.');
      return;
    }
    if (_kind == ConditionKind.inDrawnRegion && _drawnRegion == null) {
      setState(() => _error = '카메라 화면에서 구역을 먼저 그려 주세요.');
      return;
    }
    Navigator.pop(
      context,
      RuleCondition(
        kind: _kind,
        markerId: id,
        otherMarkerId: _kind == ConditionKind.markersNear ? other : null,
        threshold: needsThreshold ? threshold! : 0,
        durationSeconds: needsDuration ? duration! : 0,
        zone: _zone,
        drawnRegion: _kind == ConditionKind.inDrawnRegion ? _drawnRegion : null,
        regionInput: _regionInput,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final thresholdKind = {
      ConditionKind.movedBy,
      ConditionKind.rotatedBy,
      ConditionKind.markersNear,
    }.contains(_kind);
    final durationKind = {
      ConditionKind.markerDisappeared,
      ConditionKind.visibleFor,
      ConditionKind.inDrawnRegion,
    }.contains(_kind);
    return AlertDialog(
      title: Text(widget.initial == null ? '조건 추가' : '조건 편집'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<ConditionKind>(
                initialValue: _kind,
                decoration: const InputDecoration(labelText: '감지할 상태'),
                items: ConditionKind.values
                    .map(
                      (kind) => DropdownMenuItem(
                        value: kind,
                        child: Text(conditionKindLabel(kind)),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _kind = value ?? _kind),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _marker,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '마커 ID (0~49)'),
              ),
              if (_kind == ConditionKind.markersNear) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _other,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: '비교할 마커 ID'),
                ),
              ],
              if (_kind == ConditionKind.inZone) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<MarkerZone>(
                  initialValue: _zone,
                  decoration: const InputDecoration(labelText: '화면 영역'),
                  items: MarkerZone.values
                      .map(
                        (zone) => DropdownMenuItem(
                          value: zone,
                          child: Text(zoneLabel(zone)),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _zone = value ?? _zone),
                ),
              ],
              if (_kind == ConditionKind.inDrawnRegion) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    FocusManager.instance.primaryFocus?.unfocus();
                    final selected = await Navigator.of(context)
                        .push<RegionSelection>(
                          MaterialPageRoute(
                            builder: (_) => RegionPickerPage(
                              initialRegion: _drawnRegion,
                              initialInput: _regionInput,
                            ),
                          ),
                        );
                    if (selected != null && mounted) {
                      setState(() {
                        _drawnRegion = selected.region;
                        _regionInput = selected.input;
                        _error = null;
                      });
                    }
                  },
                  icon: const Icon(Icons.crop_free_rounded),
                  label: Text(
                    _drawnRegion == null ? '카메라에서 구역 그리기' : '구역 다시 그리기',
                  ),
                ),
                if (_drawnRegion != null)
                  Text(
                    '${_regionInput == RegionInput.phone ? '이 폰' : '다른 카메라'}의 구역이 설정됐어요. 카메라를 같은 위치에 고정해 주세요.',
                  ),
              ],
              if (thresholdKind) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _threshold,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: _kind == ConditionKind.rotatedBy
                        ? '회전 각도 (도)'
                        : '화면 너비 기준 (%)',
                    helperText: _kind == ConditionKind.markersNear
                        ? '두 마커 중심 사이의 화면상 거리'
                        : '마커의 첫 관측 위치/각도를 기준으로 비교',
                  ),
                ),
              ],
              if (durationKind) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _duration,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: _kind == ConditionKind.inDrawnRegion
                        ? '구역 안에 머무를 시간 (초)'
                        : '지속 시간 (초)',
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(onPressed: _apply, child: const Text('적용')),
      ],
    );
  }
}

class _NotificationActionDialog extends StatefulWidget {
  const _NotificationActionDialog({this.initial});
  final RuleAction? initial;

  @override
  State<_NotificationActionDialog> createState() =>
      _NotificationActionDialogState();
}

class _NotificationActionDialogState extends State<_NotificationActionDialog> {
  late final TextEditingController _title;
  late final TextEditingController _body;
  late bool _showBanner;
  late bool _playSound;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.initial?.title ?? '');
    _body = TextEditingController(text: widget.initial?.body ?? '');
    _showBanner = widget.initial?.showBanner ?? true;
    _playSound = widget.initial?.playSound ?? true;
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('알림 설정'),
    content: SizedBox(
      width: 360,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: '제목',
                hintText: '비워 두면 규칙 이름 사용',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _body,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '내용',
                hintText: '예: 공구가 지정 위치를 벗어났어요',
              ),
            ),
            const SizedBox(height: 14),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('화면 배너 표시'),
              subtitle: const Text('끄면 알림 센터에만 남깁니다'),
              value: _showBanner,
              onChanged: (value) => setState(() => _showBanner = value),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('소리 재생'),
              value: _playSound,
              onChanged: (value) => setState(() => _playSound = value),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('취소'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(
          context,
          RuleAction.notification(
            title: _title.text.trim(),
            body: _body.text.trim(),
            showBanner: _showBanner,
            playSound: _playSound,
          ),
        ),
        child: const Text('적용'),
      ),
    ],
  );
}
