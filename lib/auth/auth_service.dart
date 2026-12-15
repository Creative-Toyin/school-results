import 'package:supabase_flutter/supabase_flutter.dart';

// Teachers sign in with school code, teacher ID and login code.
// Their account email is built from the first two.
String teacherEmail(String schoolCode, String teacherId) =>
    '${teacherId.trim().toLowerCase()}@${schoolCode.trim().toLowerCase()}.cornerstreams.app';

Future<void> signInTeacher({
  required String schoolCode,
  required String teacherId,
  required String code,
}) async {
  await Supabase.instance.client.auth.signInWithPassword(
    email: teacherEmail(schoolCode, teacherId),
    password: code,
  );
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