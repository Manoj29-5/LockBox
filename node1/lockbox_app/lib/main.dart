import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'screens/login_screen.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: "AIzaSyAekHd5eyPLVHuXD3mumGFz9pZ17gQ2YJI",
      appId: "1:210069617391:android:554fbb5a2bd2285198b91a",
      messagingSenderId: "210069617391",
      projectId: "lockbox-f7759",
      databaseURL: "https://lockbox-f7759-default-rtdb.firebaseio.com",
    ),
  );
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.background,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const LockboxApp());
}

class LockboxApp extends StatelessWidget {
  const LockboxApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lockbox',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.dark(
          primary: AppColors.primary,
          secondary: AppColors.accent,
          surface: AppColors.surface,
          error: AppColors.error,
        ),
        scaffoldBackgroundColor: AppColors.background,
        
      ),
      home: const LoginScreen(),
    );
  }
}