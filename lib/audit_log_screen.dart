import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  List<Map<String, dynamic>> _logs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchLogs();
  }

  Future<void> _fetchLogs() async {
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) return;
    final dio = Dio(BaseOptions(
      baseUrl: 'https://tsk-coil-processor.onrender.com',
      headers: {'Authorization': 'Bearer $token'},
    ));
    try {
      final response = await dio.get('/admin/audit_log');
      setState(() {
        _logs = List<Map<String, dynamic>>.from(response.data);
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
      appBar: AppBar(title: const Text('Audit Log')),
      body: ListView.builder(
        itemCount: _logs.length,
        itemBuilder: (context, index) {
          final log = _logs[index];
          return ListTile(
            title: Text(log['action']),
            subtitle: Text(
                'User: ${log['user_id']} | Table: ${log['table_name']} | Record: ${log['record_id']}'),
            trailing: Text(log['timestamp']),
          );
        },
      ),
    );
  }
}
