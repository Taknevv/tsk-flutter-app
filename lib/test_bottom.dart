import 'package:flutter/material.dart';

void main() => runApp(const TestApp());

class TestApp extends StatelessWidget {
  const TestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bottom Nav Test',
      theme: ThemeData.dark(),
      home: const TestHome(),
    );
  }
}

class TestHome extends StatefulWidget {
  const TestHome({super.key});

  @override
  State<TestHome> createState() => _TestHomeState();
}

class _TestHomeState extends State<TestHome> {
  int _selectedIndex = 0;

  final List<Widget> _pages = const [
    Center(child: Text('Dashboard')),
    Center(child: Text('Add Coil')),
    Center(child: Text('Add Inspection')),
    Center(child: Text('AI Summary')),
    Center(child: Text('Export')),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bottom Nav Test')),
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomAppBar(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            IconButton(
                icon: const Icon(Icons.dashboard),
                onPressed: () => setState(() => _selectedIndex = 0)),
            IconButton(
                icon: const Icon(Icons.add_circle),
                onPressed: () => setState(() => _selectedIndex = 1)),
            IconButton(
                icon: const Icon(Icons.assignment),
                onPressed: () => setState(() => _selectedIndex = 2)),
            IconButton(
                icon: const Icon(Icons.insights),
                onPressed: () => setState(() => _selectedIndex = 3)),
            IconButton(
                icon: const Icon(Icons.download),
                onPressed: () => setState(() => _selectedIndex = 4)),
          ],
        ),
      ),
    );
  }
}
