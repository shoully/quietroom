import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quietroom/app/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Enable Full-Screen Immersive Mode
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  
  runApp(const App());
}