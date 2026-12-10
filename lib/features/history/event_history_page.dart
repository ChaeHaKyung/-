import 'package:material_ui/material_ui.dart';

import '../../app_palette.dart';
import '../../core/actions/event_history_store.dart';

class EventHistoryPage extends StatefulWidget {
  const EventHistoryPage({super.key, this.store});

  final EventHistoryStore? store;

  @override
  State<EventHistoryPage> createState() => _EventHistoryPageState();
}

class _EventHistoryPageState extends State<EventHistoryPage> {
  late final EventHistoryStore _store =
      widget.store ?? PreferencesEventHistoryStore();
  late Future<List<RecordedEvent>> _events = _store.load();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('실행 기록')),
    body: FutureBuilder<List<RecordedEvent>>(
      future: _events,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('기록을 읽을 수 없습니다.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final events = snapshot.data!;
        if (events.isEmpty) {
          return const Center(child: Text('아직 기록된 실행이 없습니다.'));
        }
        return RefreshIndicator(
          onRefresh: () async {
            setState(() => _events = _store.load());
            await _events;
          },
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            itemCount: events.length,
            separatorBuilder: (_, _) => const Divider(color: AppPalette.border),
            itemBuilder: (context, index) {
              final event = events[index];
              final time = event.occurredAt.toLocal();
              final date =
                  '${time.year}.${time.month.toString().padLeft(2, '0')}.${time.day.toString().padLeft(2, '0')} '
                  '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:${time.second.toString().padLeft(2, '0')}';
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.check_circle_outline_rounded,
                  color: AppPalette.blue,
                ),
                title: Text(
                  event.ruleName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('$date · 인식 마커 ${event.markerIds.join(', ')}'),
              );
            },
          ),
        );
      },
    ),
  );
}
