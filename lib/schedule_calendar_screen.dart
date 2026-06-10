import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ScheduleCalendarScreen extends StatefulWidget {
  const ScheduleCalendarScreen({super.key});

  @override
  State<ScheduleCalendarScreen> createState() => _ScheduleCalendarScreenState();
}

class _ScheduleCalendarScreenState extends State<ScheduleCalendarScreen> {
  Map<DateTime, List<Map<String, dynamic>>> _events = {};
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchSchedules();
  }

  Future<void> _fetchSchedules() async {
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) return;
    final dio = Dio(BaseOptions(
      baseUrl: 'https://tsk-coil-processor.onrender.com',
      headers: {'Authorization': 'Bearer $token'},
    ));
    try {
      final response = await dio.get('/schedules');
      final List data = response.data;
      final events = <DateTime, List<Map<String, dynamic>>>{};
      for (var item in data) {
        final date = DateTime.parse(item['date']);
        final key = DateTime(date.year, date.month, date.day);
        events.putIfAbsent(key, () => []).add({
          'shift': item['shift'],
          'line': item['line'],
          'rotation': item['rotation_flag'],
        });
      }
      setState(() {
        _events = events;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      print(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      appBar: AppBar(title: const Text('Shift Calendar')),
      body: Column(
        children: [
          TableCalendar(
            firstDay: DateTime.now().subtract(const Duration(days: 30)),
            lastDay: DateTime.now().add(const Duration(days: 60)),
            focusedDay: _focusedDay,
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            onDaySelected: (selected, focused) {
              setState(() {
                _selectedDay = selected;
                _focusedDay = focused;
              });
            },
            eventLoader: (day) => _events[day] ?? [],
            calendarFormat: CalendarFormat.month,
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.builder(
              itemCount: _events[_selectedDay]?.length ?? 0,
              itemBuilder: (context, index) {
                final event = _events[_selectedDay]![index];
                return ListTile(
                  title: Text('Shift: ${event['shift']}'),
                  subtitle: Text(
                      'Line: ${event['line']} | Rotation: ${event['rotation'] ? 'Yes' : 'No'}'),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
