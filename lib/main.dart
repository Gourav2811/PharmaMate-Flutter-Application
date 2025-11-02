import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';
import 'homeScreen.dart';
import 'login.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Initialize Firebase
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Optional: Firestore settings
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
      sslEnabled: true,
    );

    // ✅ Remove or enable anonymous sign-in (see step 1)
    // final auth = FirebaseAuth.instance;
    // if (auth.currentUser == null) {
    //   await auth.signInAnonymously();
    //   debugPrint('Signed in anonymously as ${auth.currentUser?.uid}');
    // }

    runApp(const MyApp());
  } catch (e) {
    // Handle Firebase init failure
    debugPrint("Firebase Init Error: $e");
    runApp(FirebaseErrorScreen(error: e.toString()));
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  final Color primaryTeal = const Color(0xFF00A389);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pharma Mate',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: primaryTeal,
        colorScheme: ColorScheme.fromSeed(seedColor: primaryTeal),
        visualDensity: VisualDensity.adaptivePlatformDensity,
        fontFamily: 'Inter',
        useMaterial3: true,
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: primaryTeal,
          selectionColor: primaryTeal.withOpacity(0.4),
          selectionHandleColor: primaryTeal,
        ),
      ),
      home: const Login(),
    );
  }
}

class FirebaseErrorScreen extends StatelessWidget {
  final String error;
  const FirebaseErrorScreen({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Initialization Error',
      home: Scaffold(
        backgroundColor: Colors.red.shade900,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Text(
              'FATAL ERROR: Firebase initialization failed.\n\n$error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 18),
            ),
          ),
        ),
      ),
    );
  }
}
