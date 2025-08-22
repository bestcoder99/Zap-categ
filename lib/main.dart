import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

void main() async{
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Zap In',
      theme: ThemeData(
        // This is the theme of your application.
        //
        // TRY THIS: Try running your application with "flutter run". You'll see
        // the application has a purple toolbar. Then, without quitting the app,
        // try changing the seedColor in the colorScheme below to Colors.green
        // and then invoke "hot reload" (save your changes or press the "hot
        // reload" button in a Flutter-supported IDE, or press "r" if you used
        // the command line to start the app).
        //
        // Notice that the counter didn't reset back to zero; the application
        // state is not lost during the reload. To reset the state, use hot
        // restart instead.
        //
        // This works for code too, not just values: Most code changes can be
        // tested with just a hot reload.
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const AuthGate(),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  // This widget is the home page of your application. It is stateful, meaning
  // that it has a State object (defined below) that contains fields that affect
  // how it looks.
  // This class is the configuration for the state. It holds the values (in this
  // case the title) provided by the parent (in this case the App widget) and
  // used by the build method of the State. Fields in a Widget subclass are
  // always marked "final".

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        // While Firebase restores session
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snap.data;
        if (user != null) {
          // Optional: require verified email
          // if (!user.emailVerified) return const VerifyEmailScreen();
          return const HomeScreen();       // 👈 already logged in
        }

        return const MyHomePage(title: 'Sign up'); // 👈 not logged in
      },
    );
  }
}


class _MyHomePageState extends State<MyHomePage> {

  final _email = TextEditingController();
final _password = TextEditingController();
final _name = TextEditingController();
final _phonenumber = TextEditingController();

bool _obscure = true;
bool _loading = false;

@override
void dispose() {
  _email.dispose();
  _password.dispose();
  super.dispose();
}

Future<void> _signUp() async {
  final name  = _name.text.trim();
  final email = _email.text.trim();
  final phone = _phonenumber.text.trim();
  final pass  = _password.text;
  void _safeSetState(VoidCallback fn) {
    if (!mounted) return;

    setState(fn);
  }

  if (name.isEmpty || email.isEmpty || pass.isEmpty) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill name, email and password')),
      );
    }
    return;
  }
  bool navigatedAway = false; // <— add this
  _safeSetState(() => _loading = true);

  try {
    // 1) Create the Auth user
    final cred = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(email: email, password: pass);

    final uid = cred.user!.uid;

    // 2) Set display name (optional)
    await cred.user!.updateDisplayName(name);

    // 3) Write Firestore profile (users/{uid})
    await FirebaseFirestore.instance.collection('users').doc(uid).set({
      'uid': uid,
      'name': name,
      'email': email,
      'phone': phone,
      'emailVerified': cred.user!.emailVerified,
      'provider': 'password',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'role': 'user',
    }, SetOptions(merge: true));

    if (!mounted) return; // <- if page got removed, stop here
   // stop executing this function after navigation
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Account created successfully!')),
    );

navigatedAway = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
    return;
    // If you navigate away after signup, do it BEFORE resetting _loading
    // so we don’t try to setState after this widget is gone.
    // Example:
    // Navigator.of(context).pushReplacement(...);
    // return; // <- ensures we skip the loading reset below on a disposed page

  } on FirebaseAuthException catch (e) {
    if (!mounted) return;
    String msg;
    switch (e.code) {
      case 'email-already-in-use':   msg = 'Email already in use.'; break;
      case 'invalid-email':          msg = 'Invalid email address.'; break;
      case 'weak-password':          msg = 'Password too weak (min 6 chars).'; break;
      case 'network-request-failed': msg = 'No network. Check your connection.'; break;
      default:                       msg = e.message ?? 'Sign up failed.';
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  } catch (_) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save profile. Please try again.')),
      );
    }
  } finally {
      _safeSetState(() => _loading = false); // safe even if widget got removed
    }
}


  @override
  Widget build(BuildContext context) {
    // This method is rerun every time setState is called, for instance as done
    // by the _incrementCounter method above.
    //
    // The Flutter framework has been optimized to make rerunning build methods
    // fast, so that you can just rebuild anything that needs updating rather
    // than having to individually change instances of widgets.
    return Scaffold(
  backgroundColor: const Color(0xFF0E0E0F),
  body: Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
          decoration: BoxDecoration(
            color: const Color(0xFF18181B),             // card
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(color: Colors.black54, blurRadius: 24, offset: Offset(0, 8)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 6),
              const Text(
                'Welcome to Zap',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                'Sign up to continue',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withOpacity(0.7)),
              ),
              const SizedBox(height: 24),

              // Email
              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 4),
                child: Text('Email Address',
                    style: TextStyle(color: Colors.white.withOpacity(0.7), fontWeight: FontWeight.w600)),
              ),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'you@example.com',
                  filled: true,
                  fillColor: const Color(0xFF202024),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFF2A2A30)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFCCFF00), width: 1.2),
                  ),
                  hintStyle: const TextStyle(color: Colors.white38),
                ),
              ),
              const SizedBox(height: 14),

              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 4),
                child: Text('Name',
                    style: TextStyle(color: Colors.white.withOpacity(0.7), fontWeight: FontWeight.w600)),
              ),
              TextField(
                controller: _name,
                keyboardType: TextInputType.name,
                textInputAction: TextInputAction.next,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'John Doe',
                  filled: true,
                  fillColor: const Color(0xFF202024),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFF2A2A30)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFCCFF00), width: 1.2),
                  ),
                  hintStyle: const TextStyle(color: Colors.white38),
                ),
              ),
              const SizedBox(height: 14),

              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 4),
                child: Text('Phone Number',
                    style: TextStyle(color: Colors.white.withOpacity(0.7), fontWeight: FontWeight.w600)),
              ),
              TextField(
                controller: _phonenumber,
                keyboardType: TextInputType.name,
                textInputAction: TextInputAction.next,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: '+1 234 567 8900',
                  filled: true,
                  fillColor: const Color(0xFF202024),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFF2A2A30)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFCCFF00), width: 1.2),
                  ),
                  hintStyle: const TextStyle(color: Colors.white38),
                ),
              ),
              const SizedBox(height: 14),

              // Password
              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 4),
                child: Text('Password',
                    style: TextStyle(color: Colors.white.withOpacity(0.7), fontWeight: FontWeight.w600)),
              ),
              TextField(
                controller: _password,
                obscureText: _obscure,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: '••••••••',
                  filled: true,
                  fillColor: const Color(0xFF202024),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFF2A2A30)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFCCFF00), width: 1.2),
                  ),
                  hintStyle: const TextStyle(color: Colors.white38),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility, color: Colors.white70),
                  ),
                ),
              ),

              // Forgot password
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {},
                  child: const Text('Forgot password?', style: TextStyle(color: Colors.white70)),
                ),
              ),

              // Sign in button
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFCCFF00),
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                 
                 onPressed: _loading ? null : _signUp,
                  child: const Text('Sign Up', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ),
              ),

              const SizedBox(height: 16),

              // Divider
              Row(
                children: [
                  Expanded(child: Container(height: 1, color: Colors.white12)),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text('or', style: TextStyle(color: Colors.white54)),
                  ),
                  Expanded(child: Container(height: 1, color: Colors.white12)),
                ],
              ),
              const SizedBox(height: 12),

              // Social buttons (UI only)

              const SizedBox(height: 16),

              // Footer
              Center(
                child: RichText(
                  text: const TextSpan(
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                    children: [
                      TextSpan(text: "Already have an account? "),
                      TextSpan(
                        text: "Log in",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                          decorationThickness: 2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);

  }
}


class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const _bg = Color(0xFF0E0E0F);
  static const _accent = Color(0xFFCCFF00);
  static const _card = Color(0xFF18181B);
  static const _field = Color(0xFF202024);
  static const _stroke = Color(0xFF2A2A30);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top bar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: const [
                          Icon(Icons.bolt_rounded, color: _accent, size: 28),
                          SizedBox(width: 8),
                          Text('ZAP',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.0,
                                  fontSize: 18)),
                        ],
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Account',
                        offset: const Offset(0, 36),
                        color: Color(0xFF1C1C20),
                        icon: const Icon(Icons.person_outline, color: Colors.white),
                        onSelected: (v) async {
                          if (v == 'logout') await FirebaseAuth.instance.signOut();
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 'logout', child: Text('Sign out')),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // Header + CTA
                  LayoutBuilder(builder: (context, c) {
                    final narrow = c.maxWidth < 640;
                    final title = Text(
                      'My Queues',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: narrow ? 32 : 40,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                      ),
                    );
                    final subtitle = const Text(
                      'Track your virtual queue positions',
                      style: TextStyle(color: Color(0xFFAEB0B7), fontSize: 16),
                    );
                    final cta = ElevatedButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text(' Join Queue'),
                      onPressed: () async {
                            final id = await _showEnterQueueDialog(context);        // step 1
                            if (id == null) return;

                            final data = await _fetchQueueDoc(id);                  // step 2
                            if (data == null) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context)
                                    .showSnackBar(SnackBar(content: Text('Queue "$id" not found')));
                              }
                              return;
                            }

                            final keys = _configKeys(data);                         // step 3
                            if (keys.isEmpty) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context)
                                    .showSnackBar(const SnackBar(content: Text('No config found')));
                              }
                              return;
                            }

                            final selected = await _showConfigKeyPicker(context, keys); // step 4
                            if (selected == null) return;

  await _joinQueue(context: context, queueId: id, selectedKey: selected);
                            // TODO: continue your flow with queueId + selected key
                            if (context.mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(content: Text('Queue $id • Selected: $selected')));
                            }
                          },

                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.black,
                        shape: const StadiumBorder(),
                        elevation: 0,
                        padding:
                            const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
                        textStyle: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 16),
                      ),
                    );

                    if (narrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          title,
                          const SizedBox(height: 8),
                          subtitle,
                          const SizedBox(height: 16),
                          Align(alignment: Alignment.centerLeft, child: cta),
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              title,
                              const SizedBox(height: 8),
                              subtitle,
                            ],
                          ),
                        ),
                        const SizedBox(width: 24),
                        cta,
                      ],
                    );
                  }),

                  const SizedBox(height: 24),
const Expanded(child: _QueuePositionsList()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Opens a modal dialog to input a Queue ID and returns it.
  static Future<String?> _showJoinQueueDialog(BuildContext context) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return Dialog(
          backgroundColor: _card,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Title + close
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Join Queue',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      splashRadius: 20,
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close, color: Colors.white70),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Label
                const Text(
                  'Enter Queue ID',
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),

                // Input
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'e.g. 246224',
                    hintStyle: const TextStyle(color: Colors.white38),
                    filled: true,
                    fillColor: _field,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 16),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: _stroke),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          const BorderSide(color: _accent, width: 1.2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Join button
                SizedBox(
                  height: 54,
                  child: ElevatedButton(
                    onPressed: () {
                      final id = controller.text.trim();
                      if (id.isEmpty) return;
                      Navigator.of(ctx).pop(id);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.black,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      textStyle: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                    child: const Text('Next'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    controller.dispose();
    return result;
  }
  // ————————— Step 1: enter code dialog —————————
static Future<String?> _showEnterQueueDialog(BuildContext context) async {
  final controller = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) {
      return Dialog(
        backgroundColor: _card,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Join Queue',
                      style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                  ),
                  IconButton(
                    splashRadius: 20,
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close, color: Colors.white70),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text('Enter Queue ID',
                  style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'e.g. 246224',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true, fillColor: _field,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: _stroke),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: _accent, width: 1.2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: () {
                    final id = controller.text.trim();
                    if (id.isEmpty) return;
                    Navigator.of(ctx).pop(id); // return the entered id
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent, foregroundColor: Colors.black,
                    elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  child: const Text('Next'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
  controller.dispose();
  return result;
}

// ————————— Step 2: fetch Firestore doc —————————
static Future<Map<String, dynamic>?> _fetchQueueDoc(String id) async {
  try {
    final snap = await FirebaseFirestore.instance.collection('queues').doc(id).get();
    if (!snap.exists) return null;
    return snap.data();
  } catch (e) {
    debugPrint('fetchQueue error: $e');
    return null;
  }
}

// ————————— Step 3: extract & sort config keys —————————
static List<String> _configKeys(Map<String, dynamic> data) {
  final cfg = (data['config'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
  final keys = cfg.keys.map((k) => k.toString()).toList();
  // numeric-aware sort: 2, 4, 6 … else lexicographic
  keys.sort((a, b) {
    final ai = int.tryParse(a), bi = int.tryParse(b);
    if (ai != null && bi != null) return ai.compareTo(bi);
    return a.compareTo(b);
  });
  return keys;
}

// ————————— Step 4: picker of keys only —————————
static Future<String?> _showConfigKeyPicker(BuildContext context, List<String> keys) async {
  int selected = 0;
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: _card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return SafeArea(
        top: false,
        child: SizedBox(
          height: 300,
          child: Column(
            children: [
              const SizedBox(height: 12),
              const Text('Choose Option',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
              const Divider(color: Colors.white12),
              Expanded(
                child: CupertinoPicker(
                  itemExtent: 44,
                  useMagnifier: true,
                  magnification: 1.05,
                  onSelectedItemChanged: (i) => selected = i,
                  children: [
                    for (final k in keys)
                      Center(child: Text(k, style: const TextStyle(color: Colors.white, fontSize: 18))),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent, foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), elevation: 0,
                      textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(keys[selected]),
                    child: const Text('Confirm'),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

static Future<void> _joinQueue({
  
  required BuildContext context,
  required String queueId,
  required String selectedKey,   // e.g. "2", "4", "6"
}) async {
  final auth = FirebaseAuth.instance;
  final uid = auth.currentUser?.uid;

print(uid);
  if (uid == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Please sign in first.')),
    );
    return;
  }

  try {
    // pull your saved profile (from signup)
    final userSnap =
        await FirebaseFirestore.instance.collection('users').doc(uid).get();
    final profile = userSnap.data() ?? {};

    // build the document we’ll write under the queue
    final joinData = {
      'uid': uid,
      'name': profile['name'] ?? auth.currentUser?.displayName,
      'email': profile['email'] ?? auth.currentUser?.email,
      'phone': profile['phone'],
      'categ': selectedKey,                // 👈 the chosen config key
      'status': 'waiting',                 // optional
      'joinedAt': FieldValue.serverTimestamp(),
      'source': 'app',
    };

    // write using UID as doc id (idempotent: no duplicates per user)
    await FirebaseFirestore.instance
        .collection('queues')
        .doc(queueId)
        .collection('users')
        .doc(uid)
        .set(joinData, SetOptions(merge: true));

    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .update({
      'queues': FieldValue.arrayUnion([queueId]), 
    });
await Future.delayed(const Duration(seconds: 1)); // Sync delay
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Joined queue $queueId')),
      );
    }
  } on FirebaseException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not join queue: ${e.message}')),
      );
    }
  }
}

}

// ---------- Queue Positions List ----------
class _QueuePositionsList extends StatelessWidget {
  const _QueuePositionsList();

  static const _card = Color(0xFF18181B);
  static const _accent = Color(0xFFCCFF00);

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Center(
        child: Text('Please sign in', style: TextStyle(color: Colors.white70)),
      );
    }

    final userDoc =
        FirebaseFirestore.instance.collection('users').doc(uid).snapshots();

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: userDoc,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snap.data?.data() ?? {};
        final queues = (data['queues'] as List?)?.cast<String>() ?? const <String>[];

        if (queues.isEmpty) {
          return const _EmptyQueues();
        }

        return ListView.separated(
          itemCount: queues.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, i) => _QueuePositionTile(queueId: queues[i]),
        );
      },
    );
  }
}

class _EmptyQueues extends StatelessWidget {
  const _EmptyQueues();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: const [
        Icon(Icons.hourglass_empty, color: Colors.white24, size: 48),
        SizedBox(height: 12),
        Text('No active queues yet',
            style: TextStyle(color: Colors.white70, fontSize: 16)),
        SizedBox(height: 4),
        Text('Tap “+ Join Queue” to get started',
            style: TextStyle(color: Colors.white38, fontSize: 13)),
      ],
    );
  }
}
class QueueInfo {
  final int? perPersonMins;
  final String? name;
  final String? location;
  final String? landmark;

  QueueInfo({this.perPersonMins, this.name, this.location, this.landmark});
}

Stream<QueueInfo> _queueInfo(String queueId, String category) {
  final docStream =
      FirebaseFirestore.instance.collection('queues').doc(queueId).snapshots();

  return docStream.map((snap) {
    final data = snap.data();
    if (data == null) return QueueInfo();

    final cfg = (data['config'] as Map?)?.map((k, v) => MapEntry(k.toString(), v));
    final raw = cfg?[category];

    int? perMin;
    if (raw is int) perMin = raw;
    if (raw is num) perMin = raw.toInt();
    if (raw is String) perMin = int.tryParse(raw);

    return QueueInfo(
      perPersonMins: perMin,
      name: data['name']?.toString(),
      location: data['location']?.toString(),
      landmark: data['landmark']?.toString(),
    );
  });
}

// ---------- Single Queue Tile (computes position) ----------
class _QueuePositionTile extends StatelessWidget {
  final String queueId;
  const _QueuePositionTile({super.key, required this.queueId});

  static const _card = Color(0xFF18181B);
  static const _accent = Color(0xFFCCFF00);

@override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    final uid = FirebaseAuth.instance.currentUser!.uid;

    final myDocStream = db
        .collection('queues')
        .doc(queueId)
        .collection('users')
        .doc(uid)
        .snapshots();

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: myDocStream,
      builder: (context, mySnap) {
        if (mySnap.connectionState == ConnectionState.waiting) {
          return _tileSkeleton();
        }
        if (!(mySnap.data?.exists ?? false)) {
          return _tileMessage(
            title: 'Queue $queueId',
            subtitle: 'You are not in this queue',
          );
        }
        final my = mySnap.data!.data()!;
        final myCateg = (my['categ'] ?? '').toString();
        print('My category: $myCateg, Type: ${myCateg.runtimeType}, Full data: $my, Timestamp: ${DateTime.now()}');

        if (myCateg.isEmpty) {
          return _tileMessage(
            title: 'Queue $queueId',
            subtitle: 'No category on your entry',
          );
        }

        final listStream = db
            .collection('queues')
            .doc(queueId)
            .collection('users')
            .where('categ', isEqualTo: myCateg)
            .orderBy('joinedAt')
            .snapshots();

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: listStream,
          builder: (context, listSnap) {

            if (listSnap.hasError) {
      debugPrint('listStream ERROR: ${listSnap.error}');
      return _tileMessage(
        title: 'Queue $queueId',
        subtitle: 'Error: ${listSnap.error}',
      );
    }
            if (listSnap.connectionState == ConnectionState.waiting) {
              return _tileSkeleton();
            }
            final docs = listSnap.data?.docs ?? [];
            print('Query results for categ $myCateg at ${DateTime.now()}: ${docs.map((d) => d.data()).toList()}');
            final idx = docs.indexWhere((d) => d.id == uid);
            if (idx < 0) {
              print('No match found for uid $uid in query results');
              return _tileMessage(
                title: 'Queue $queueId',
                subtitle: 'Entry not found in category $myCateg',
              );
            }
            final position = idx + 1;
            final total = docs.length;
            final ahead = idx;

          return StreamBuilder<QueueInfo>(
  stream: _queueInfo(queueId, myCateg),
  builder: (context, infoSnap) {
    final info = infoSnap.data;
    final perMin = info?.perPersonMins;
    final estMins = (perMin != null) ? ahead * perMin : null;

    // build a location line
    String? locLine;
    if (info?.name != null || info?.location != null || info?.landmark != null) {
      locLine = [
        if (info?.name?.isNotEmpty ?? false) info!.name,
        if (info?.location?.isNotEmpty ?? false) info!.location,
        if (info?.landmark?.isNotEmpty ?? false) info!.landmark,
      ].join(' • ');
    }

    return _positionTile(
      queueId: queueId,
      category: myCateg,
      position: position,
      total: total,
      ahead: ahead,
      extraSubtitle: (perMin == null)
          ? 'Estimating…'
          : '${_fmtMins(estMins!)} • ETA ${_fmtEtaFromNow(estMins)}',
      locationLine: locLine, // 👈 new line
    );
  },
);


          },
        );
      },
    );
  }

  // ---------- UI bits ----------
  Widget _positionTile({
    required String queueId,
    required String category,
    required int position,
    required int total,
    required int ahead,
    String? extraSubtitle,
    String? locationLine,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
  children: [
    const Icon(Icons.bolt_rounded, color: _accent, size: 26),
    const SizedBox(width: 12),
    Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // (optional) if you fetched queue name, show it; else fallback
          Text(
            'Queue $queueId',
            // or: queueName ?? 'Queue $queueId'
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 4),

          // category + total + waiting time/ETA
          Text(
            [
              'Category $category • $total in line',
              if (extraSubtitle != null) extraSubtitle,
            ].join(' • '),
            style: const TextStyle(color: Colors.white60, fontSize: 13),
          ),

          // ▼ NEW: location / landmark / name line (only if provided)
          if (locationLine != null) ...[
            const SizedBox(height: 4),
            Text(
              locationLine!,
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ],
        ],
      ),
    ),
    const SizedBox(width: 12),
    Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          '$position',
          style: const TextStyle(
            color: _accent,
            fontSize: 28,
            fontWeight: FontWeight.w900,
            height: 1.0,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          ahead == 1 ? '1 ahead' : '$ahead ahead',
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ],
    ),
  ],
),

    );
  }

  Widget _tileMessage({required String title, required String subtitle}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: Colors.white54),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(subtitle,
                    style:
                        const TextStyle(color: Colors.white60, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

String _fmtMins(int mins) {
  if (mins < 60) return '~ $mins min';
  final h = mins ~/ 60, m = mins % 60;
  return m == 0 ? '~ ${h}h' : '~ ${h}h ${m}m';
}

String _fmtEtaFromNow(int mins) {
  final eta = DateTime.now().add(Duration(minutes: mins));
  final hh = eta.hour % 12 == 0 ? 12 : eta.hour % 12;
  final mm = eta.minute.toString().padLeft(2, '0');
  final ampm = eta.hour >= 12 ? 'PM' : 'AM';
  return '$hh:$mm $ampm';
}

/// Stream the per-category wait minutes from queues/{queueId}.config[category]
Stream<int?> _waitPerCategoryMinutes(String queueId, String category) {
  final docStream = FirebaseFirestore.instance.collection('queues').doc(queueId).snapshots();
  return docStream.map((snap) {
    final data = snap.data();
    final cfg = (data?['config'] as Map?)?.map((k, v) => MapEntry(k.toString(), v));
    final raw = cfg?[category];
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw);
    return null;
  });
}

  Widget _tileSkeleton() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(width: 26, height: 26, decoration: const BoxDecoration(color: Colors.white10, shape: BoxShape.circle)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 14, width: 120, color: Colors.white10),
                const SizedBox(height: 8),
                Container(height: 12, width: 180, color: Colors.white10),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(height: 28, width: 28, color: Colors.white10),
        ],
      ),
    );
  }
}