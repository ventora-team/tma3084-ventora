import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/session.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/ai/data/ai_service.dart';
import 'features/complaints/data/supabase_complaint_store.dart';
import 'features/complaints/domain/complaint_box.dart';
import 'app/router.dart';
import 'core/theme/theme.dart';

const supabaseUrl = 'https://pdnhqcjlyszohoxnxzeg.supabase.co';

// Publishable key: safe to ship in the app, the database access rules do the protecting.
const supabaseKey = 'sb_publishable_vRkxG31woLGV4b4GakiGGw_zWkYL-Uk';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
  runApp(MawarApp(complaints: ComplaintBox(store: SupabaseComplaintStore())));
}

Future<void> signInWithUsername(String username, String password) async {
  final auth = Supabase.instance.client.auth;
  final res = await auth.signInWithPassword(
    email: '${username.trim().toLowerCase()}@mawarcake.example.com',
    password: password,
  );
  final userId = res.user!.id;
  final row = await Supabase.instance.client
      .from('profiles')
      .select('role, active')
      .eq('id', userId)
      .single();

  if (row['active'] != true) {
    await auth.signOut();
    throw Exception('inactive account');
  }
  currentRole.value = switch (row['role']) {
    'owner' => Role.owner,
    'admin' => Role.admin,
    _ => Role.staff,
  };
}

class MawarApp extends StatelessWidget {
  const MawarApp({super.key, required this.complaints});

  final ComplaintBox complaints;

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return MaterialApp(
      title: 'Mawar Cake House',
      theme: mawarTheme(),
      home: StreamBuilder<AuthState>(
        stream: auth.onAuthStateChange,
        builder: (context, _) => auth.currentSession == null
            ? LoginScreen(
                onSignIn: (username, password, rememberMe) =>
                    signInWithUsername(username, password),
              )
            : HomePage(
                draft: draftWithSupabase,
                complaints: complaints,
                onAiApproved: logAiApproval,
                onSignOut: () async {
                  complaints.clearLocal();
                  currentRole.value = Role.staff;
                  await auth.signOut();
                },
              ),
      ),
    );
  }
}
