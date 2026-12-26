import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/session.dart';
import 'features/auth/presentation/change_password_screen.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/ai/data/ai_service.dart';
import 'features/complaints/data/supabase_complaint_store.dart';
import 'features/complaints/domain/complaint_box.dart';
import 'features/enquiries/data/supabase_enquiry_store.dart';
import 'features/enquiries/domain/enquiry.dart';
import 'features/templates/data/supabase_template_store.dart';
import 'features/templates/domain/reply_template.dart';
import 'app/router.dart';
import 'core/theme/theme.dart';

const supabaseUrl = 'https://pdnhqcjlyszohoxnxzeg.supabase.co';

// Publishable key: safe to ship in the app, the database access rules do the protecting.
const supabaseKey = 'sb_publishable_vRkxG31woLGV4b4GakiGGw_zWkYL-Uk';

/// False while a sign-in is loading the profile (role and must_change_password).
/// The app waits on this so the home page never shows before the password check (SRS FR-11).
final ValueNotifier<bool> sessionProfileReady = ValueNotifier<bool>(false);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
  if (Supabase.instance.client.auth.currentSession != null) {
    try {
      await loadRoleForSession();
    } catch (_) {
      currentRole.value = Role.staff; // safe default if the profile can't load
    }
  }
  sessionProfileReady.value = true;
  runApp(
    MawarApp(
      complaints: ComplaintBox(store: SupabaseComplaintStore()),
      templates: TemplateBox(SupabaseTemplateStore()),
      enquiries: EnquiryBox(SupabaseEnquiryStore()),
    ),
  );
}

/// Reads the signed-in user's role from profiles. Returns false, after signing out, if the account is inactive.
Future<bool> loadRoleForSession() async {
  final client = Supabase.instance.client;
  final user = client.auth.currentUser;
  if (user == null) return false;

  final row = await client
      .from('profiles')
      .select('role, active, must_change_password')
      .eq('id', user.id)
      .single();

  if (row['active'] != true) {
    await client.auth.signOut();
    return false;
  }

  currentRole.value = roleFromProfile(row['role']);
  mustChangePassword.value = row['must_change_password'] == true;
  return true;
}

Future<void> signInWithUsername(String username, String password) async {
  sessionProfileReady.value = false;
  try {
    await Supabase.instance.client.auth.signInWithPassword(
      email: '${username.trim().toLowerCase()}@mawarcake.example.com',
      password: password,
    );
    if (!await loadRoleForSession()) {
      throw Exception('inactive account');
    }
  } finally {
    sessionProfileReady.value = true;
  }
}

class MawarApp extends StatelessWidget {
  const MawarApp({
    super.key,
    required this.complaints,
    this.templates,
    this.enquiries,
  });

  final ComplaintBox complaints;
  final TemplateBox? templates;
  final EnquiryBox? enquiries;

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return MaterialApp(
      title: 'Mawar Cake House',
      theme: mawarTheme(),
      home: StreamBuilder<AuthState>(
        stream: auth.onAuthStateChange,
        builder: (context, _) {
          if (auth.currentSession == null) {
            return LoginScreen(
              onSignIn: (username, password, rememberMe) =>
                  signInWithUsername(username, password),
            );
          }
          return ValueListenableBuilder<bool>(
            valueListenable: sessionProfileReady,
            builder: (context, ready, _) => ready
                ? _signedInHome(auth)
                : const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  ),
          );
        },
      ),
    );
  }

  Widget _signedInHome(GoTrueClient auth) {
    return ValueListenableBuilder<bool>(
      valueListenable: mustChangePassword,
      builder: (context, mustChange, _) => mustChange
          ? ChangePasswordScreen(
              onDone: () => mustChangePassword.value = false,
              onSignOut: () async {
                complaints.clearLocal();
                enquiries?.clearLocal();
                mustChangePassword.value = false;
                currentRole.value = Role.staff;
                await auth.signOut();
              },
            )
          : HomePage(
              draft: draftWithSupabase,
              draftWithLanguage: draftWithSupabase,
              complaints: complaints,
              templates: templates,
              enquiries: enquiries,
              onAiApproved: logAiApproval,
              onSignOut: () async {
                complaints.clearLocal();
                enquiries?.clearLocal();
                currentRole.value = Role.staff;
                mustChangePassword.value = false;
                await auth.signOut();
              },
            ),
    );
  }
}
