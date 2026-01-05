import 'package:flutter/material.dart';
import 'screens/camera_screen.dart';
import 'screens/audiobook_screen.dart';

void main() {
  runApp(const VisionVoiceApp());
}

class VisionVoiceApp extends StatelessWidget {
  const VisionVoiceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MainPage(),
    );
  }
}

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int _currentIndex = 0;

  final List<Widget> _pages = const [
    CameraScreen(),
    AudioBookScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_currentIndex],

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() => _currentIndex = index);
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.camera_alt),
            label: "Kamera",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.menu_book),
            label: "Sesli Kitap",
          ),
        ],
      ),
    );
  }
}
