// Creates many staff logins in one go, all or nothing.
// Every row is checked first. If any row fails, nothing is kept.
// A blank Staff ID is filled in from the school code: SSST01, SSST02 ...

import { createClient } from 'npm:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const ROLES = ['principal', 'vice_principal', 'class_teacher', 'subject_teacher'];
const MAX_ROWS = 500;
const ID_PATTERN = /^[a-z0-9]{2,20}$/;

type Row = {
  staffId: string;
  fullName: string;
  role: string;
  loginCode: string;
  row: number;
  auto: boolean;
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

// Names compare without case, extra spaces or the order of spaces.
function normName(name: unknown) {
  return String(name ?? '').trim().replace(/\s+/g, ' ').toLowerCase();
}

// Same rule the app uses to sign a teacher in.
function teacherEmail(schoolCode: string, staffId: string) {
  return `${staffId.trim().toLowerCase()}@${schoolCode.trim().toLowerCase()}.cornerstreams.app`;
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') {
    return json({ error: 'Use POST.' }, 405);
  }

  const url = Deno.env.get('SUPABASE_URL')!;
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')!;
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const authHeader = req.headers.get('Authorization') ?? '';

  // Who is calling?
  const caller = createClient(url, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const admin = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  // Pass the sign-in token in directly, as create-staff does.
  const token = authHeader.replace('Bearer ', '');
  if (!token) {
    return json({ error: 'Please sign in again.' }, 401);
  }
  const { data: userData, error: userErr } = await caller.auth.getUser(token);
  if (userErr || !userData.user) {
    return json({ error: 'Please sign in again.' }, 401);
  }

  // Only the school admin can add staff, same rule as create-staff.
  const { data: membership, error: memErr } = await admin
    .from('school_members')
    .select('school_id, role')
    .eq('user_id', userData.user.id)
    .eq('role', 'admin')
    .maybeSingle();
  if (memErr) {
    return json({ error: 'Could not check your access.' }, 500);
  }
  if (!membership) {
    return json({ error: 'Only the school admin can add staff.' }, 403);
  }
  const schoolId = membership.school_id as string;

  const { data: school, error: schoolErr } = await admin
    .from('schools')
    .select('code')
    .eq('id', schoolId)
    .single();
  if (schoolErr || !school?.code) {
    return json({ error: 'Could not find your school code.' }, 500);
  }

  // Read the list that was sent.
  let body: any;
  try {
    body = await req.json();
  } catch {
    return json({ error: 'The list could not be read.' }, 400);
  }
  const rawRows: any[] | null = Array.isArray(body?.rows) ? body.rows : null;
  if (!rawRows || rawRows.length === 0) {
    return json({ error: 'No staff rows were sent.' }, 400);
  }
  if (rawRows.length > MAX_ROWS) {
    return json({ error: `Send at most ${MAX_ROWS} staff rows at a time.` }, 400);
  }

  // 1. Check every row before anything is created.
  const problems: string[] = [];
  const seen = new Map<string, number>();
  const rows: Row[] = [];

  rawRows.forEach((r, i) => {
    const row = i + 1;
    const typedId = String(r?.staffId ?? '').trim().toLowerCase();
    const fullName = String(r?.fullName ?? '').trim();
    const role = String(r?.role ?? '').trim();
    const loginCode = String(r?.loginCode ?? '');
    const auto = typedId === '';

    if (!auto && !ID_PATTERN.test(typedId)) {
      problems.push(`Row ${row}: Teacher ID must be 2 to 20 letters or numbers.`);
    }
    if (fullName.length < 2) {
      problems.push(`Row ${row}: Type the full name (at least 2 letters).`);
    }
    if (!ROLES.includes(role)) {
      problems.push(`Row ${row}: Role "${role}" is not in the list.`);
    }
    if (loginCode.length < 6) {
      problems.push(`Row ${row}: The login code must be at least 6 characters.`);
    }
    if (!auto) {
      if (seen.has(typedId)) {
        problems.push(
          `Row ${row}: Teacher ID "${typedId}" is already used on row ${seen.get(typedId)}.`,
        );
      } else {
        seen.set(typedId, row);
      }
    }
    rows.push({ staffId: typedId, fullName, role, loginCode, row, auto });
  });

  // 2. Check typed Teacher IDs are not already used in this school.
  const typedIds = [...seen.keys()];
  if (typedIds.length > 0) {
    const { data: existing, error: exErr } = await admin
      .from('school_members')
      .select('staff_id')
      .eq('school_id', schoolId)
      .in('staff_id', typedIds);
    if (exErr) {
      return json({ error: 'Nothing was saved.', problems: ['Could not check existing Teacher IDs.'] }, 500);
    }
    for (const e of existing ?? []) {
      problems.push(`Teacher ID "${e.staff_id}" already exists in your school.`);
    }
  }

  if (problems.length > 0) {
    return json({ error: 'Nothing was saved.', problems }, 400);
  }

  // 2b. Same names: stop and list them, unless the admin confirmed they are different people.
  if (body?.confirmSameNames !== true) {
    const { data: staffNow, error: nameErr } = await admin
      .from('school_members')
      .select('staff_id, full_name, role')
      .eq('school_id', schoolId);
    if (nameErr) {
      return json({ error: 'Nothing was saved.', problems: ['Could not check existing names.'] }, 500);
    }
    const duplicates: { row: number; name: string; matches: string[] }[] = [];
    for (const r of rows) {
      const key = normName(r.fullName);
      const existing = (staffNow ?? [])
        .filter((e) => normName(e.full_name) === key)
        .map((e) => `${e.staff_id} (${e.role})`);
      const earlier = rows
        .filter((o) => o.row < r.row && normName(o.fullName) === key)
        .map((o) => `row ${o.row} in this list`);
      if (existing.length > 0 || earlier.length > 0) {
        duplicates.push({ row: r.row, name: r.fullName, matches: [...existing, ...earlier] });
      }
    }
    if (duplicates.length > 0) {
      return json({ error: 'Same names found. Nothing was saved yet.', duplicates }, 409);
    }
  }

  // 3. Fill in blank Teacher IDs: school code, then T, then 01, 02, 03 ...
  //    Numbers already in use in this school, or typed in this list, are skipped.
  const prefix = `${school.code.trim().toLowerCase()}t`;
  const { data: samePrefix, error: prefErr } = await admin
    .from('school_members')
    .select('staff_id')
    .eq('school_id', schoolId)
    .like('staff_id', `${prefix}%`);
  if (prefErr) {
    return json({ error: 'Nothing was saved.', problems: ['Could not read existing Teacher IDs.'] }, 500);
  }
  const used = new Set<string>([
    ...seen.keys(),
    ...(samePrefix ?? []).map((e) => String(e.staff_id)),
  ]);
  let next = 1;
  for (const r of rows) {
    if (!r.auto) continue;
    let id: string;
    do {
      id = `${prefix}${String(next).padStart(2, '0')}`;
      next++;
    } while (used.has(id));
    if (!ID_PATTERN.test(id)) {
      return json({ error: 'Nothing was saved.', problems: ['The school code is too long to make Teacher IDs.'] }, 400);
    }
    used.add(id);
    r.staffId = id;
  }

  // 4. Create the logins one by one. If any step fails, remove the ones already made.
  const createdUserIds: string[] = [];
  try {
    const memberRows: Record<string, string>[] = [];
    for (const r of rows) {
      const { data, error } = await admin.auth.admin.createUser({
        email: teacherEmail(school.code, r.staffId),
        password: r.loginCode,
        email_confirm: true,
      });
      if (error || !data.user) {
        throw new Error(
          `Row ${r.row}: could not create the login for "${r.staffId}". ${error?.message ?? ''}`.trim(),
        );
      }
      createdUserIds.push(data.user.id);
      memberRows.push({
        user_id: data.user.id,
        school_id: schoolId,
        role: r.role,
        staff_id: r.staffId,
        full_name: r.fullName,
      });
    }

    // 5. Save every staff member in one step.
    const { error: insErr } = await admin.from('school_members').insert(memberRows);
    if (insErr) {
      throw new Error(`Could not save the staff list. ${insErr.message}`);
    }
  } catch (e) {
    for (const id of createdUserIds) {
      await admin.auth.admin.deleteUser(id);
    }
    return json(
      { error: 'Nothing was saved.', problems: [(e as Error).message] },
      500,
    );
  }

  return json({ created: rows.length, staffIds: rows.map((r) => r.staffId) });
});
