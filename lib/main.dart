import 'package:knightout/app/app.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  KnightOutApp.configureSystemUi();
  runApp(const KnightOutApp());
}
