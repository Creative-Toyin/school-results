import 'package:supabase_flutter/supabase_flutter.dart';

// Teachers sign in with school code, teacher ID and login code.
// Their account email is built from the first two.
String teacherEmail(String schoolCode, String teacherId) =>
    '${teacherId.trim().toLowerCase()}@${schoolCode.trim().toLowerCase()}.cornerstreams.app';

// Thrown when a teacher's password is right but the admin has not finished setup.
class SetupNotFinishedException implements Exception {
  const SetupNotFinishedException();
}

Future<void> signInTeacher({
  required String schoolCode,
  required String teacherId,
  required String code,
}) async {
  final client = Supabase.instance.client;
  await client.auth.signInWithPassword(
    email: teacherEmail(schoolCode, teacherId),
    password: code,
  );
  try {
    final userId = client.auth.currentUser!.id;
    final membership = await client
        .from('school_members')
        .select('school_id')
        .eq('user_id', userId)
        .limit(1)
        .single();
    final school = await client
        .from('schools')
        .select('setup_completed_at')
        .eq('id', membership['school_id'] as String)
        .single();
    if (school['setup_completed_at'] == null) {
      await client.auth.signOut();
      throw const SetupNotFinishedException();
    }
  } on SetupNotFinishedException {
    rethrow;
  } catch (_) {
    // If the check fails for any other reason, do not leave the teacher signed in.
    await client.auth.signOut();
    rethrow;
  }
}

Future<void> signInAdmin({
  required String email,
  required String password,
}) async {
  await Supabase.instance.client.auth.signInWithPassword(
    email: email.trim(),
    password: password,
  );
}

Future<void> signOut() => Supabase.instance.client.auth.signOut();