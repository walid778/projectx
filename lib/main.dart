
import 'package:material_ui/material_ui.dart';
import 'package:projectx/screens/home_page.dart';
import 'package:projectx/utils/app_theme.dart';
import 'package:projectx/utils/logging.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  

  setupLogging();
  
  runApp(const SeraEditorApp());
}

class SeraEditorApp extends StatelessWidget {
  const SeraEditorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const HomePage(),
    );
  }
}
