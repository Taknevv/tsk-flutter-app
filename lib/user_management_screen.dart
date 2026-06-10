import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// -------------------------------------------------------------
// Confidential Password Dialog
// -------------------------------------------------------------
class ConfidentialPasswordDialog extends StatelessWidget {
  const ConfidentialPasswordDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final passwordController = TextEditingController();
    const correctPassword = "admin1234"; // Change to your desired PIN

    return AlertDialog(
      title: const Text("Confidential Access"),
      content: TextField(
        controller: passwordController,
        obscureText: true,
        decoration: const InputDecoration(labelText: "Enter Admin PIN"),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        ElevatedButton(
          onPressed: () {
            if (passwordController.text == correctPassword) {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const UserManagementScreen()),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Wrong password!")),
              );
            }
          },
          child: const Text("Enter"),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------
// User Management Screen
// -------------------------------------------------------------
class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  Future<void> _fetchUsers() async {
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) return;
    final dio = Dio(BaseOptions(
      baseUrl: 'https://tsk-coil-processor.onrender.com',
      headers: {'Authorization': 'Bearer $token'},
    ));
    try {
      final response = await dio.get('/admin/users');
      setState(() {
        _users = List<Map<String, dynamic>>.from(response.data);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      print(e);
    }
  }

  Future<void> _addUser() async {
    final formKey = GlobalKey<FormState>();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    final nameController = TextEditingController();
    String role = 'cgl_admin';
    String line = 'CGL';
    String inspectorId = '';

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Add New User"),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: emailController,
                  decoration: const InputDecoration(labelText: "Email"),
                  validator: (v) => v!.isEmpty ? "Required" : null,
                ),
                TextFormField(
                  controller: passwordController,
                  decoration: const InputDecoration(labelText: "Password"),
                  obscureText: true,
                  validator: (v) => v!.isEmpty ? "Required" : null,
                ),
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: "Name"),
                  validator: (v) => v!.isEmpty ? "Required" : null,
                ),
                DropdownButtonFormField<String>(
                  initialValue: role,
                  items: const [
                    DropdownMenuItem(
                        value: 'cgl_admin', child: Text('CGL Admin')),
                    DropdownMenuItem(
                        value: 'cal_admin', child: Text('CAL Admin')),
                    DropdownMenuItem(
                        value: 'rcl_admin', child: Text('RCL Admin')),
                    DropdownMenuItem(
                        value: 'inspector', child: Text('Inspector')),
                  ],
                  onChanged: (v) => setState(() => role = v!),
                  decoration: const InputDecoration(labelText: "Role"),
                ),
                if (role != 'inspector')
                  DropdownButtonFormField<String>(
                    initialValue: line,
                    items: const [
                      DropdownMenuItem(value: 'CGL', child: Text('CGL')),
                      DropdownMenuItem(value: 'CAL', child: Text('CAL')),
                      DropdownMenuItem(value: 'RCL', child: Text('RCL')),
                    ],
                    onChanged: (v) => setState(() => line = v!),
                    decoration: const InputDecoration(labelText: "Line"),
                  ),
                if (role == 'inspector')
                  TextFormField(
                    decoration:
                        const InputDecoration(labelText: "Inspector ID"),
                    onChanged: (v) => inspectorId = v,
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              const storage = FlutterSecureStorage();
              final token = await storage.read(key: 'token');
              if (token == null) return;
              final dio = Dio(BaseOptions(
                baseUrl: 'https://tsk-coil-processor.onrender.com',
                headers: {'Authorization': 'Bearer $token'},
              ));
              try {
                await dio.post('/register', data: {
                  'email': emailController.text,
                  'password': passwordController.text,
                  'role': role,
                  'line': role == 'inspector' ? null : line,
                  'inspector_id': role == 'inspector' ? inspectorId : null,
                  'name': nameController.text,
                });
                Navigator.pop(context);
                _fetchUsers();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("User added successfully")),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Error: $e")),
                );
              }
            },
            child: const Text("Add"),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteUser(int userId, String email) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete User"),
        content: Text("Delete $email?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) return;
    final dio = Dio(BaseOptions(
      baseUrl: 'https://tsk-coil-processor.onrender.com',
      headers: {'Authorization': 'Bearer $token'},
    ));
    try {
      await dio.delete('/admin/users/$userId');
      _fetchUsers();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("User deleted")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text("User Management")),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: ElevatedButton.icon(
              onPressed: _addUser,
              icon: const Icon(Icons.add),
              label: const Text("Add New User"),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _users.length,
              itemBuilder: (context, index) {
                final user = _users[index];
                return ListTile(
                  title: Text(user['email']),
                  subtitle: Text(
                      "Role: ${user['role']} | Name: ${user['name'] ?? ''}"),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _deleteUser(user['id'], user['email']),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
