import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:async';

class LiveOeeScreen extends StatefulWidget {
  const LiveOeeScreen({super.key});

  @override
  State<LiveOeeScreen> createState() => _LiveOeeScreenState();
}

class _LiveOeeScreenState extends State<LiveOeeScreen> {
  Map<String, double> _oee = {'CGL': 0, 'CAL': 0, 'RCL': 0};
  String _timestamp = '';
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _fetchOee();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _fetchOee());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetchOee() async {
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) return;
    final dio = Dio(BaseOptions(
      baseUrl: 'https://tsk-coil-processor.onrender.com',
      headers: {'Authorization': 'Bearer $token'},
    ));
    try {
      final response = await dio.get('/api/live/oee');
      setState(() {
        _oee = {
          'CGL': response.data['CGL'].toDouble(),
          'CAL': response.data['CAL'].toDouble(),
          'RCL': response.data['RCL'].toDouble(),
        };
        _timestamp = response.data['timestamp'];
      });
    } catch (e) {
      print(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Live OEE Dashboard')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildGauge('CGL', _oee['CGL']!),
            const SizedBox(height: 20),
            _buildGauge('CAL', _oee['CAL']!),
            const SizedBox(height: 20),
            _buildGauge('RCL', _oee['RCL']!),
            const SizedBox(height: 20),
            Text('Last updated: $_timestamp',
                style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildGauge(String line, double value) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(line,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            LinearProgressIndicator(
                value: value / 100,
                backgroundColor: Colors.grey,
                color: value > 80
                    ? Colors.green
                    : value > 60
                        ? Colors.orange
                        : Colors.red),
            const SizedBox(height: 10),
            Text('${value.toStringAsFixed(1)}%',
                style: const TextStyle(fontSize: 24)),
          ],
        ),
      ),
    );
  }
}
