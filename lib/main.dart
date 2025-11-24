import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'log_in.dart';
import 'sign_up.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'song_lyrics_display/navigation/lyrics_page.dart';
import 'pages/account_info_page.dart';
import 'otp_service.dart';
import 'otp_verification_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Aexor',
      theme: ThemeData(
        primarySwatch: Colors.green,
        scaffoldBackgroundColor: Colors.black,
      ),
      home: const HomeScreen(),
      routes: {
        '/lyrics': (_) => const LyricsPage(),
        '/account': (_) => const AccountInfoPage(),
        '/login': (_) => const HomeScreen(),
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _googleLoading = false;

  Future<void> _signInWithGoogle(BuildContext context) async {
    setState(() => _googleLoading = true);

    try {
      final GoogleSignIn googleSignIn = GoogleSignIn();
      await googleSignIn.signOut(); // always fresh login

      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        setState(() => _googleLoading = false);
        return;
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await FirebaseAuth.instance.signInWithCredential(credential);
      final user = userCredential.user;

      // Get user info
      final fullName = user?.displayName ?? "";
      final email = user?.email ?? "";
      final photoUrl = user?.photoURL ?? "";

      // Split full name
      List<String> parts = fullName.trim().split(" ");
      String firstName = parts.length > 1 ? parts.sublist(0, parts.length - 1).join(" ") : fullName;
      String lastName = parts.length > 1 ? parts.last : "";

      final users = FirebaseFirestore.instance.collection('users');
      final userDoc = await users.doc(user!.uid).get();

      // Save user if new
      if (!userDoc.exists) {
        await users.doc(user.uid).set({
          'first_name': firstName,
          'last_name': lastName,
          'full_name': fullName,
          'email': email,
          'photo_url': photoUrl,
          'isGoogleUser': true,
          'isVerified': false, // flag for OTP verification
          'created_at': DateTime.now(),
        });
      }

      if (!mounted) return;

      // Send OTP
      final otp = await OTPService.sendOtpToEmail(email);

      // Go to OTP page
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OtpVerificationPage(
            email: email,
            otp: otp,
            userId: user.uid,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Google Sign-In failed: $e"), backgroundColor: Colors.red),
      );
    } finally {
      if (!mounted) return;
      setState(() => _googleLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.headphones, color: Color(0xFF1DB954), size: 110),
              const SizedBox(height: 20),
              const Text(
                'Aexor',
                style: TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 50),

              // Create Account
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    CupertinoPageRoute(builder: (_) => const SignUpScreen()),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1DB954),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                  child: const Text('Create an Account', style: TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 20),

              // Login
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    CupertinoPageRoute(builder: (_) => const LoginScreen()),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    side: const BorderSide(color: Color(0xFF1DB954), width: 2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                  child: const Text('Login', style: TextStyle(color: Color(0xFF1DB954), fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 40),

              // Google Sign-In
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: _googleLoading ? null : () => _signInWithGoogle(context),
                  icon: _googleLoading
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Image.asset('assets/logo/google2.png', height: 24),
                  label: Text(
                    _googleLoading ? 'Signing in...' : 'Continue with Google',
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
