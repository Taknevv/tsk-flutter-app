import 'dart:io';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:share_plus/share_plus.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'user_management_screen.dart';
import 'schedule_calendar_screen.dart';
import 'audit_log_screen.dart';
import 'live_oee_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthModel()),
        ChangeNotifierProvider(create: (_) => ThemeModel()),
      ],
      child: const TskApp(),
    ),
  );
}

// ---------- Theme Model ----------
class ThemeModel extends ChangeNotifier {
  bool _isDark = true;
  bool get isDark => _isDark;

  ThemeModel() {
    _loadTheme();
  }

  void toggleTheme() {
    _isDark = !_isDark;
    _saveTheme();
    notifyListeners();
  }

  Future<void> _loadTheme() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    _isDark = prefs.getBool('isDark') ?? true;
    notifyListeners();
  }

  Future<void> _saveTheme() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setBool('isDark', _isDark);
  }
}

// ---------- Auth Model ----------
class AuthModel extends ChangeNotifier {
  final storage = FlutterSecureStorage();
  String? token;
  String? role;
  String? line;
  String? inspectorId;
  bool isLoading = false;
  final String baseUrl = 'https://tsk-coil-processor.onrender.com';

  Future<bool> login(String email, String password) async {
    isLoading = true;
    notifyListeners();
    try {
      final dio = Dio(BaseOptions(
          baseUrl: baseUrl, connectTimeout: const Duration(seconds: 10)));
      final response = await dio.post(
        '/login',
        data: {'username': email, 'password': password},
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      if (response.statusCode == 200) {
        token = response.data['access_token'];
        await storage.write(key: 'token', value: token);
        await fetchUserRole();
        await registerFcmToken();
        isLoading = false;
        notifyListeners();
        return true;
      }
    } catch (e) {
      print(e);
    }
    isLoading = false;
    notifyListeners();
    return false;
  }

  Future<void> fetchUserRole() async {
    final token = await storage.read(key: 'token');
    if (token == null) return;
    try {
      final dio = Dio(BaseOptions(
          baseUrl: baseUrl, headers: {'Authorization': 'Bearer $token'}));
      final response = await dio.get('/me');
      if (response.statusCode == 200) {
        role = response.data['role'];
        line = response.data['line'];
        inspectorId = response.data['inspector_id'];
        notifyListeners();
      }
    } catch (e) {
      print('Role fetch error: $e');
    }
  }

  Future<void> registerFcmToken() async {
    FirebaseMessaging messaging = FirebaseMessaging.instance;
    NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      String? fcmToken = await messaging.getToken();
      if (fcmToken != null && token != null) {
        try {
          final dio = Dio(BaseOptions(
            baseUrl: baseUrl,
            headers: {'Authorization': 'Bearer $token'},
          ));
          await dio.post('/user/fcm_token', data: {'token': fcmToken});
          print('FCM token registered');
        } catch (e) {
          print('FCM token registration failed: $e');
        }
      }
    }
  }

  Future<void> logout() async {
    await storage.delete(key: 'token');
    token = null;
    role = null;
    line = null;
    inspectorId = null;
    notifyListeners();
  }
}

// ---------- App ----------
class TskApp extends StatelessWidget {
  const TskApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeModel = Provider.of<ThemeModel>(context);
    final auth = Provider.of<AuthModel>(context);

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message.notification?.body ?? "New notification"),
          backgroundColor: Colors.blue,
        ),
      );
    });

    return MaterialApp(
      title: 'TSK Coil Inspector',
      theme: themeModel.isDark ? _darkTheme() : _lightTheme(),
      home: auth.token == null
          ? const LoginScreen()
          : auth.role == null
              ? const Scaffold(body: Center(child: CircularProgressIndicator()))
              : const HomeScreen(),
    );
  }

  ThemeData _darkTheme() {
    return ThemeData.dark().copyWith(
      primaryColor: const Color(0xFF1F4E79),
      scaffoldBackgroundColor: const Color(0xFF0A1628),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF0D1B2A),
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        labelStyle: TextStyle(color: Colors.white70),
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: Colors.white30),
        ),
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: Color(0xFF1F4E79)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1F4E79),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  ThemeData _lightTheme() {
    return ThemeData.light().copyWith(
      primaryColor: const Color(0xFF1F4E79),
      scaffoldBackgroundColor: Colors.white,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF1F4E79),
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        labelStyle: TextStyle(color: Colors.black87),
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: Colors.grey),
        ),
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: Color(0xFF1F4E79)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1F4E79),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

// ---------- Login Screen ----------
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthModel>(context);
    final emailController = TextEditingController();
    final passwordController = TextEditingController();

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0A1628),
              Color(0xFF1A2A4A),
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.analytics, size: 80, color: Color(0xFF1F4E79)),
                const SizedBox(height: 16),
                const Text(
                  'TSK Coil Inspector',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Workforce Optimization & AI Analytics',
                  style: TextStyle(fontSize: 16, color: Colors.white70),
                ),
                const SizedBox(height: 48),
                TextField(
                  controller: emailController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    labelStyle: TextStyle(color: Colors.white70),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Colors.white30),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Color(0xFF1F4E79)),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: passwordController,
                  obscureText: true,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    labelStyle: TextStyle(color: Colors.white70),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Colors.white30),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Color(0xFF1F4E79)),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: auth.isLoading
                      ? null
                      : () async {
                          bool ok = await auth.login(
                              emailController.text, passwordController.text);
                          if (!ok) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Login failed')),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1F4E79),
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: auth.isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Login', style: TextStyle(fontSize: 18)),
                ),
                const Spacer(),
                const Column(
                  children: [
                    Divider(color: Colors.white24),
                    SizedBox(height: 16),
                    Text(
                      'Coil Inspection & Workforce Optimization',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Predictive scheduling • Real‑time fatigue monitoring • AI‑driven insights',
                      style: TextStyle(fontSize: 11, color: Colors.white54),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Developed by MVV & MKS',
                      style: TextStyle(fontSize: 11, color: Colors.white38),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------- Home Screen (role‑based tabs) ----------
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthModel>(context);
    final role = auth.role;
    final themeModel = Provider.of<ThemeModel>(context);

    List<Widget> screens;
    List<Map<String, dynamic>> navItems;

    if (role == 'ua') {
      screens = const [
        DashboardScreen(),
        CoilEntryScreen(),
        InspectionEntryScreen(),
        AISummaryScreen(),
        ExportScreen(),
        ScheduleCalendarScreen(),
        AuditLogScreen(),
        LiveOeeScreen(),
      ];
      navItems = [
        {'icon': Icons.dashboard, 'label': 'Dash', 'index': 0},
        {'icon': Icons.add_circle, 'label': 'Coil', 'index': 1},
        {'icon': Icons.assignment, 'label': 'Inspect', 'index': 2},
        {'icon': Icons.insights, 'label': 'AI', 'index': 3},
        {'icon': Icons.download, 'label': 'Export', 'index': 4},
        {'icon': Icons.calendar_today, 'label': 'Schedule', 'index': 5},
        {'icon': Icons.history, 'label': 'Audit', 'index': 6},
        {'icon': Icons.speed, 'label': 'OEE', 'index': 7},
      ];
    } else if (role == 'cgl_admin' ||
        role == 'cal_admin' ||
        role == 'rcl_admin') {
      screens = const [
        DashboardScreen(),
        CoilEntryScreen(),
        InspectionEntryScreen(),
        AISummaryScreen(),
        ScheduleCalendarScreen(),
        LiveOeeScreen(),
      ];
      navItems = [
        {'icon': Icons.dashboard, 'label': 'Dash', 'index': 0},
        {'icon': Icons.add_circle, 'label': 'Coil', 'index': 1},
        {'icon': Icons.assignment, 'label': 'Inspect', 'index': 2},
        {'icon': Icons.insights, 'label': 'AI', 'index': 3},
        {'icon': Icons.calendar_today, 'label': 'Schedule', 'index': 4},
        {'icon': Icons.speed, 'label': 'OEE', 'index': 5},
      ];
    } else {
      screens = const [
        InspectorDashboardScreen(),
        ScheduleCalendarScreen(),
      ];
      navItems = [
        {'icon': Icons.person, 'label': 'My Dash', 'index': 0},
        {'icon': Icons.calendar_today, 'label': 'Schedule', 'index': 1},
      ];
    }

    if (_selectedIndex >= screens.length) _selectedIndex = 0;

    return Scaffold(
      appBar: AppBar(
        title: Text('TSK – ${role ?? ''}'),
        actions: [
          IconButton(
            icon: Icon(themeModel.isDark ? Icons.light_mode : Icons.dark_mode),
            onPressed: () => themeModel.toggleTheme(),
          ),
          IconButton(onPressed: auth.logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: screens[_selectedIndex]),
          Container(
            height: 56,
            color: themeModel.isDark ? Colors.grey[900] : Colors.grey[300],
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: navItems.map((item) {
                final index = item['index'] as int;
                final isSelected = _selectedIndex == index;
                return InkWell(
                  onTap: () => setState(() => _selectedIndex = index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(item['icon'] as IconData,
                          color: isSelected
                              ? Colors.blue
                              : (themeModel.isDark
                                  ? Colors.white54
                                  : Colors.black54)),
                      Text(item['label'] as String,
                          style: TextStyle(
                              fontSize: 12,
                              color: isSelected
                                  ? Colors.blue
                                  : (themeModel.isDark
                                      ? Colors.white54
                                      : Colors.black54))),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Loading Overlay ----------
class LoadingOverlay extends StatelessWidget {
  final Widget child;
  final bool isLoading;

  const LoadingOverlay(
      {super.key, required this.child, required this.isLoading});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (isLoading)
          Container(
            color: Colors.black54,
            child: const Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }
}

// ---------- Dashboard Screen ----------
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic> _kpis = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchKPIs();
  }

  Future<void> _fetchKPIs() async {
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) return;
    final dio = Dio(BaseOptions(headers: {'Authorization': 'Bearer $token'}));
    const baseUrl = 'https://tsk-coil-processor.onrender.com';
    try {
      final coilsResp = await dio.get('$baseUrl/coils');
      final inspectionsResp = await dio.get('$baseUrl/inspections');
      final meResp = await dio.get('$baseUrl/me');
      setState(() {
        _kpis = {
          'coils': coilsResp.data.length,
          'inspections': inspectionsResp.data.length,
          'inspectors': 3,
          'role': meResp.data['role'],
        };
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthModel>(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0A1628),
              Color(0xFF1A2A4A),
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 1.2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _buildCard('Total Coils', _kpis['coils'].toString(), Colors.blue),
              _buildCard(
                  'Inspections', _kpis['inspections'].toString(), Colors.green),
              _buildCard(
                  'Inspectors', _kpis['inspectors'].toString(), Colors.orange),
              _buildCard('Your Role', _kpis['role'], Colors.purple),
            ],
          ),
        ),
      ),
      floatingActionButton: auth.role == 'ua'
          ? FloatingActionButton.extended(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => const ConfidentialPasswordDialog(),
                );
              },
              icon: const Icon(Icons.admin_panel_settings),
              label: const Text("Manage Users"),
            )
          : null,
    );
  }

  Widget _buildCard(String title, String value, Color color) {
    return Card(
      elevation: 6,
      shadowColor: color.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      color: color.withValues(alpha: 0.15),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withValues(alpha: 0.2),
              color.withValues(alpha: 0.05),
            ],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(title,
                  style: const TextStyle(fontSize: 16, color: Colors.white70)),
              const SizedBox(height: 12),
              Text(value,
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: color,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- Add Coil Screen ----------
class CoilEntryScreen extends StatefulWidget {
  const CoilEntryScreen({super.key});

  @override
  State<CoilEntryScreen> createState() => _CoilEntryScreenState();
}

class _CoilEntryScreenState extends State<CoilEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _coilIdController = TextEditingController();
  final _lengthController = TextEditingController();
  final _speedController = TextEditingController();
  final _defectCountController = TextEditingController();
  final _defectPositionsController = TextEditingController();
  String _selectedLine = 'CGL';
  DateTime _startDateTime = DateTime.now();
  DateTime _endDateTime = DateTime.now();
  bool _isSubmitting = false;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) return;
    const baseUrl = 'https://tsk-coil-processor.onrender.com';
    final dio = Dio(BaseOptions(
        baseUrl: baseUrl, connectTimeout: const Duration(seconds: 10)));
    try {
      await dio.post(
        '/coils',
        data: {
          'coil_id': _coilIdController.text,
          'line': _selectedLine,
          'start_datetime': _startDateTime.toIso8601String(),
          'end_datetime': _endDateTime.toIso8601String(),
          'length_m': double.parse(_lengthController.text),
          'speed_mps': double.parse(_speedController.text),
          'defect_count': int.parse(_defectCountController.text),
          'defect_positions_m': _defectPositionsController.text,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Coil added')));
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Coil')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                  controller: _coilIdController,
                  decoration: const InputDecoration(labelText: 'Coil ID'),
                  validator: (v) => v!.isEmpty ? 'Required' : null),
              DropdownButtonFormField<String>(
                initialValue: _selectedLine,
                items: ['CGL', 'CAL', 'RCL']
                    .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                    .toList(),
                onChanged: (v) => setState(() => _selectedLine = v!),
                decoration: const InputDecoration(labelText: 'Line'),
              ),
              ListTile(
                title: Text('Start: ${_startDateTime.toString()}'),
                trailing: IconButton(
                    icon: const Icon(Icons.calendar_today),
                    onPressed: () async {
                      final picked = await showDatePicker(
                          context: context,
                          initialDate: _startDateTime,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030));
                      if (picked != null) {
                        final time = await showTimePicker(
                            context: context,
                            initialTime:
                                TimeOfDay.fromDateTime(_startDateTime));
                        if (time != null) {
                          setState(() => _startDateTime = DateTime(
                              picked.year,
                              picked.month,
                              picked.day,
                              time.hour,
                              time.minute));
                        }
                      }
                    }),
              ),
              ListTile(
                title: Text('End: ${_endDateTime.toString()}'),
                trailing: IconButton(
                    icon: const Icon(Icons.calendar_today),
                    onPressed: () async {
                      final picked = await showDatePicker(
                          context: context,
                          initialDate: _endDateTime,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030));
                      if (picked != null) {
                        final time = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay.fromDateTime(_endDateTime));
                        if (time != null) {
                          setState(() => _endDateTime = DateTime(
                              picked.year,
                              picked.month,
                              picked.day,
                              time.hour,
                              time.minute));
                        }
                      }
                    }),
              ),
              TextFormField(
                  controller: _lengthController,
                  decoration: const InputDecoration(labelText: 'Length (m)'),
                  keyboardType: TextInputType.number,
                  validator: (v) => v!.isEmpty ? 'Required' : null),
              TextFormField(
                  controller: _speedController,
                  decoration: const InputDecoration(labelText: 'Speed (m/s)'),
                  keyboardType: TextInputType.number,
                  validator: (v) => v!.isEmpty ? 'Required' : null),
              TextFormField(
                  controller: _defectCountController,
                  decoration: const InputDecoration(labelText: 'Defect Count'),
                  keyboardType: TextInputType.number,
                  validator: (v) => v!.isEmpty ? 'Required' : null),
              TextFormField(
                  controller: _defectPositionsController,
                  decoration: const InputDecoration(
                      labelText: 'Defect Positions (comma separated)')),
              const SizedBox(height: 20),
              ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const CircularProgressIndicator()
                      : const Text('Submit')),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- Add Inspection Screen (with defect types) ----------
class InspectionEntryScreen extends StatefulWidget {
  const InspectionEntryScreen({super.key});

  @override
  State<InspectionEntryScreen> createState() => _InspectionEntryScreenState();
}

class _InspectionEntryScreenState extends State<InspectionEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _coilIdController = TextEditingController();
  final _inspectorIdController = TextEditingController();
  final _fatigueController = TextEditingController();
  final _missedController = TextEditingController();
  DateTime _inspectionStart = DateTime.now();
  DateTime _inspectionEnd = DateTime.now();
  bool _isSubmitting = false;

  List<DefectType> _defectTypes = [];
  final List<Map<String, dynamic>> _selectedDefects = [];

  @override
  void initState() {
    super.initState();
    _fetchDefectTypes();
  }

  Future<void> _fetchDefectTypes() async {
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) return;
    final dio = Dio(BaseOptions(headers: {'Authorization': 'Bearer $token'}));
    const baseUrl = 'https://tsk-coil-processor.onrender.com';
    try {
      final response = await dio.get('$baseUrl/defect_types');
      final List data = response.data;
      setState(() {
        _defectTypes = data
            .map((d) => DefectType(
                  id: d['id'],
                  name: d['name'],
                  severity: d['severity'],
                  line: d['line'],
                ))
            .toList();
      });
    } catch (e) {
      print(e);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) return;
    const baseUrl = 'https://tsk-coil-processor.onrender.com';
    final dio = Dio(BaseOptions(
        baseUrl: baseUrl, connectTimeout: const Duration(seconds: 10)));
    try {
      await dio.post(
        '/inspections',
        data: {
          'coil_id': int.parse(_coilIdController.text),
          'inspector_id': _inspectorIdController.text,
          'inspection_start': _inspectionStart.toIso8601String(),
          'inspection_end': _inspectionEnd.toIso8601String(),
          'fatigue_score_post': int.parse(_fatigueController.text),
          'missed_defects_estimated': int.parse(_missedController.text),
          'defects': _selectedDefects
              .map((d) => {
                    'defect_type_id': d['defectTypeId'],
                    'position_m': d['position'],
                    'quantity': d['quantity'],
                  })
              .toList(),
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Inspection added')));
      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Inspection')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                  controller: _coilIdController,
                  decoration:
                      const InputDecoration(labelText: 'Coil ID (number)'),
                  keyboardType: TextInputType.number,
                  validator: (v) => v!.isEmpty ? 'Required' : null),
              TextFormField(
                  controller: _inspectorIdController,
                  decoration: const InputDecoration(labelText: 'Inspector ID'),
                  validator: (v) => v!.isEmpty ? 'Required' : null),
              ListTile(
                title: Text('Start: ${_inspectionStart.toString()}'),
                trailing: IconButton(
                    icon: const Icon(Icons.calendar_today),
                    onPressed: () async {
                      final picked = await showDatePicker(
                          context: context,
                          initialDate: _inspectionStart,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030));
                      if (picked != null) {
                        final time = await showTimePicker(
                            context: context,
                            initialTime:
                                TimeOfDay.fromDateTime(_inspectionStart));
                        if (time != null) {
                          setState(() => _inspectionStart = DateTime(
                              picked.year,
                              picked.month,
                              picked.day,
                              time.hour,
                              time.minute));
                        }
                      }
                    }),
              ),
              ListTile(
                title: Text('End: ${_inspectionEnd.toString()}'),
                trailing: IconButton(
                    icon: const Icon(Icons.calendar_today),
                    onPressed: () async {
                      final picked = await showDatePicker(
                          context: context,
                          initialDate: _inspectionEnd,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030));
                      if (picked != null) {
                        final time = await showTimePicker(
                            context: context,
                            initialTime:
                                TimeOfDay.fromDateTime(_inspectionEnd));
                        if (time != null) {
                          setState(() => _inspectionEnd = DateTime(
                              picked.year,
                              picked.month,
                              picked.day,
                              time.hour,
                              time.minute));
                        }
                      }
                    }),
              ),
              TextFormField(
                  controller: _fatigueController,
                  decoration:
                      const InputDecoration(labelText: 'Fatigue Score Post'),
                  keyboardType: TextInputType.number,
                  validator: (v) => v!.isEmpty ? 'Required' : null),
              TextFormField(
                  controller: _missedController,
                  decoration: const InputDecoration(
                      labelText: 'Missed Defects Estimated'),
                  keyboardType: TextInputType.number,
                  validator: (v) => v!.isEmpty ? 'Required' : null),
              const Divider(),
              const Text('Defects (optional)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ..._selectedDefects.asMap().entries.map((entry) {
                int idx = entry.key;
                var defect = entry.value;
                return Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: defect['defectTypeId'],
                        items: _defectTypes
                            .map((dt) => DropdownMenuItem(
                                value: dt.id, child: Text(dt.name)))
                            .toList(),
                        onChanged: (val) => setState(
                            () => _selectedDefects[idx]['defectTypeId'] = val),
                        decoration:
                            const InputDecoration(labelText: 'Defect Type'),
                      ),
                    ),
                    Expanded(
                      child: TextFormField(
                        initialValue: defect['position']?.toString() ?? '',
                        decoration:
                            const InputDecoration(labelText: 'Position (m)'),
                        onChanged: (val) => setState(() => _selectedDefects[idx]
                            ['position'] = double.tryParse(val)),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    Expanded(
                      child: TextFormField(
                        initialValue: defect['quantity']?.toString() ?? '1',
                        decoration: const InputDecoration(labelText: 'Qty'),
                        onChanged: (val) => setState(() => _selectedDefects[idx]
                            ['quantity'] = int.tryParse(val) ?? 1),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    IconButton(
                        icon: const Icon(Icons.remove_circle),
                        onPressed: () =>
                            setState(() => _selectedDefects.removeAt(idx))),
                  ],
                );
              }),
              ElevatedButton(
                onPressed: () => setState(() => _selectedDefects.add(
                    {'defectTypeId': null, 'position': null, 'quantity': 1})),
                child: const Text('Add Defect'),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const CircularProgressIndicator()
                      : const Text('Submit')),
            ],
          ),
        ),
      ),
    );
  }
}

class DefectType {
  final int id;
  final String name;
  final int severity;
  final String line;
  DefectType(
      {required this.id,
      required this.name,
      required this.severity,
      required this.line});
}

// ---------- AI Summary Screen ----------
class AISummaryScreen extends StatefulWidget {
  const AISummaryScreen({super.key});

  @override
  State<AISummaryScreen> createState() => _AISummaryScreenState();
}

class _AISummaryScreenState extends State<AISummaryScreen> {
  List<FlSpot> _forecastSpots = [];
  List<FlSpot> _fatigueSpots = [];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _fetchAIData();
  }

  Future<void> _fetchAIData() async {
    setState(() => _loading = true);
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) return;
    final auth = Provider.of<AuthModel>(context, listen: false);
    final dio = Dio(BaseOptions(headers: {'Authorization': 'Bearer $token'}));
    const baseUrl = 'https://tsk-coil-processor.onrender.com';

    String forecastUrl;
    String fatigueUrl;

    if (auth.role == 'ua') {
      forecastUrl = '$baseUrl/api/a1/forecast';
      fatigueUrl = '$baseUrl/api/a4/fatigue_predict';
    } else if (auth.role == 'cgl_admin' ||
        auth.role == 'cal_admin' ||
        auth.role == 'rcl_admin') {
      final line = auth.role!.split('_')[0].toUpperCase();
      forecastUrl = '$baseUrl/api/a1/forecast/line?line=$line';
      fatigueUrl = '$baseUrl/api/a4/fatigue_predict';
    } else if (auth.role == 'inspector') {
      forecastUrl = '';
      fatigueUrl =
          '$baseUrl/api/a4/fatigue_predict/inspector?inspector_id=${auth.inspectorId}';
    } else {
      forecastUrl = '$baseUrl/api/a1/forecast';
      fatigueUrl = '$baseUrl/api/a4/fatigue_predict';
    }

    try {
      if (forecastUrl.isNotEmpty) {
        final forecastResp = await dio.get(forecastUrl);
        final forecastData = forecastResp.data as List;
        setState(() {
          _forecastSpots = forecastData
              .map((e) => FlSpot(e['hour'].toDouble(), e['defects'].toDouble()))
              .toList();
        });
      } else {
        setState(() => _forecastSpots = []);
      }

      final fatigueResp = await dio.get(fatigueUrl);
      final fatigueData = fatigueResp.data as List;
      setState(() {
        _fatigueSpots = fatigueData
            .map((e) => FlSpot(e['hour'].toDouble(), e['fatigue'].toDouble()))
            .toList();
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isInspector = Provider.of<AuthModel>(context).role == 'inspector';
    if (_error.isNotEmpty) {
      return Center(child: Text('Error: $_error'));
    }
    return LoadingOverlay(
      isLoading: _loading,
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              if (!isInspector) ...[
                const Text('A1 Demand Forecast',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                SizedBox(
                  height: 200,
                  child: LineChart(LineChartData(
                    gridData: const FlGridData(show: true),
                    titlesData: const FlTitlesData(show: true),
                    borderData: FlBorderData(show: true),
                    lineBarsData: [
                      LineChartBarData(
                          spots: _forecastSpots,
                          isCurved: true,
                          color: Colors.blue)
                    ],
                  )),
                ),
                const SizedBox(height: 30),
              ],
              const Text('A4 Fatigue Prediction',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              SizedBox(
                height: 200,
                child: LineChart(LineChartData(
                  gridData: const FlGridData(show: true),
                  titlesData: const FlTitlesData(show: true),
                  borderData: FlBorderData(show: true),
                  lineBarsData: [
                    LineChartBarData(
                        spots: _fatigueSpots, isCurved: true, color: Colors.red)
                  ],
                )),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- Export Screen (Excel + PDF) ----------
class ExportScreen extends StatelessWidget {
  const ExportScreen({super.key});

  Future<void> _exportExcel(BuildContext context) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) {
      Navigator.pop(context);
      return;
    }
    final dio = Dio(BaseOptions(
      baseUrl: 'https://tsk-coil-processor.onrender.com',
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ));
    try {
      final response = await dio.get(
        '/export',
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
          responseType: ResponseType.bytes,
        ),
      );
      Navigator.pop(context);
      if (response.statusCode == 200) {
        final docDir = await getApplicationDocumentsDirectory();
        final outPath = '${docDir.path}/TSK_Final_Results.xlsx';
        await File(outPath).writeAsBytes(response.data);
        final result = await OpenFile.open(outPath);
        if (result.type == ResultType.done) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Excel file saved and opened')),
          );
        } else {
          await Share.shareXFiles([XFile(outPath)],
              text: 'TSK Inspection Results');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Excel saved. Share sheet opened.')),
          );
        }
      }
    } catch (e) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    }
  }

  Future<void> _exportPdf(BuildContext context) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) {
      Navigator.pop(context);
      return;
    }
    final dio = Dio(BaseOptions(
      baseUrl: 'https://tsk-coil-processor.onrender.com',
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ));
    try {
      final response = await dio.get(
        '/export/pdf',
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
          responseType: ResponseType.bytes,
        ),
      );
      Navigator.pop(context);
      if (response.statusCode == 200) {
        final docDir = await getApplicationDocumentsDirectory();
        final outPath = '${docDir.path}/TSK_Report.pdf';
        await File(outPath).writeAsBytes(response.data);
        final result = await OpenFile.open(outPath);
        if (result.type == ResultType.done) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('PDF report saved and opened')),
          );
        } else {
          await Share.shareXFiles([XFile(outPath)],
              text: 'TSK Inspection Report');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('PDF saved. Share sheet opened.')),
          );
        }
      }
    } catch (e) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF export failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ElevatedButton(
            onPressed: () => _exportExcel(context),
            child: const Text('Download Excel Report'),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => _exportPdf(context),
            child: const Text('Download PDF Report'),
          ),
        ],
      ),
    );
  }
}

// ---------- Inspector Dashboard (with historical fatigue) ----------
class InspectorDashboardScreen extends StatefulWidget {
  const InspectorDashboardScreen({super.key});

  @override
  State<InspectorDashboardScreen> createState() =>
      _InspectorDashboardScreenState();
}

class _InspectorDashboardScreenState extends State<InspectorDashboardScreen> {
  List<FlSpot> _historySpots = [];
  List<FlSpot> _predictionSpots = [];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _loading = true);
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) return;
    final auth = Provider.of<AuthModel>(context, listen: false);
    final dio = Dio(BaseOptions(headers: {'Authorization': 'Bearer $token'}));
    const baseUrl = 'https://tsk-coil-processor.onrender.com';

    try {
      final historyResp = await dio.get('$baseUrl/inspector/fatigue_history');
      final predictionResp = await dio.get(
          '$baseUrl/api/a4/fatigue_predict/inspector?inspector_id=${auth.inspectorId}');
      final historyData = historyResp.data as List;
      final predictionData = predictionResp.data as List;
      setState(() {
        _historySpots = historyData
            .asMap()
            .entries
            .map((e) => FlSpot(e.key.toDouble(), e.value['fatigue'].toDouble()))
            .toList();
        _predictionSpots = predictionData
            .map((e) => FlSpot(e['hour'].toDouble(), e['fatigue'].toDouble()))
            .toList();
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error.isNotEmpty) return Center(child: Text('Error: $_error'));
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const Text('Fatigue History (last 30 days)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          SizedBox(
              height: 200,
              child: LineChart(LineChartData(
                lineBarsData: [
                  LineChartBarData(
                      spots: _historySpots, isCurved: false, color: Colors.blue)
                ],
                titlesData: const FlTitlesData(show: true),
                gridData: const FlGridData(show: true),
                borderData: FlBorderData(show: true),
              ))),
          const SizedBox(height: 30),
          const Text('Fatigue Prediction (next 12 hours)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          SizedBox(
              height: 200,
              child: LineChart(LineChartData(
                lineBarsData: [
                  LineChartBarData(
                      spots: _predictionSpots,
                      isCurved: true,
                      color: Colors.red)
                ],
                titlesData: const FlTitlesData(show: true),
                gridData: const FlGridData(show: true),
                borderData: FlBorderData(show: true),
              ))),
        ],
      ),
    );
  }
}
