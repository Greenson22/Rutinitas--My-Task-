import 'package:flutter/material.dart';
import '../../../../core/presentation/widgets/drawer_menu.dart';

class MyQuizScreen extends StatelessWidget {
  const MyQuizScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MyQuiz'),
      ),
      drawer: const DrawerMenu(isMyQuizActive: true),
      body: const SizedBox.shrink(),
    );
  }
}
