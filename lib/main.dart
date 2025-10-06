import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:submission_ml/pages/splash_screen.dart';
import 'providers/camera_provider.dart';
import 'services/ml_service.dart';

List<CameraDescription> cameras = [];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  try {
    await Firebase.initializeApp();
    print('Firebase initialized successfully');
  } catch (e) {
    print('Error initializing Firebase: $e');
  }

  // Initialize cameras
  try {
    cameras = await availableCameras();
  } catch (e) {
    print('Error getting cameras: $e');
  }

  final mlService = MLService();
  await mlService.initializeFromAssets();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<MLService>(
          create: (_) => MLService(),
          dispose: (_, service) => service.dispose(),
        ),
        ChangeNotifierProxyProvider<MLService, CameraProvider>(
          create: (context) => CameraProvider(
            cameras,
            Provider.of<MLService>(context, listen: false),
          ),
          update: (context, mlService, previous) =>
              previous ?? CameraProvider(cameras, mlService),
        ),
      ],
      child: MaterialApp(
        title: 'Food Detection App',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          primarySwatch: Colors.green,
          useMaterial3: true,
          appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
        ),
        home: const SplashScreen(),
      ),
    );
  }
}
