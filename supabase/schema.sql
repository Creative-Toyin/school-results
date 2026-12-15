create extension if not exists pgcrypto;

create table schools (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  theme_color text not null default '#0A5DB5',
  logo_path text,
  terms_version text,
  terms_accepted_at timestamptz,
  created_at timestamptz not null default now()
);

create table school_members (
  user_id uuid not null references auth.users(id) on delete cascade,
  school_id uuid not null references schools(id) on delete cascade,
  role text not null check (role in ('admin','principal','class_teacher','subject_teacher')),
  primary key (user_id, school_id)
);

create table classes (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  name text not null
);

create table students (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  class_id uuid not null references classes(id) on delete cascade,
  full_name text not null,
  admission_no text not null,
  age int check (age between 1 and 30),
  unique (school_id, admission_no)
);

create table subjects (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  name text not null,
  exam_objective int not null default 0 check (exam_objective >= 0),
  exam_theory int not null default 0 check (exam_theory >= 0),
  exam_practical int not null default 0 check (exam_practical >= 0),
  check (exam_objective + exam_theory + exam_practical = 80)
);

create table subject_assignments (
  school_id uuid not null references schools(id) on delete cascade,
  class_id uuid not null references classes(id) on delete cascade,
  subject_id uuid not null references subjects(id) on delete cascade,
  teacher_id uuid not null references auth.users(id) on delete cascade,
  primary key (class_id, subject_id)
);

create table scores (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  student_id uuid not null references students(id) on delete cascade,
  subject_id uuid not null references subjects(id) on delete cascade,
  session text not null,
  term int not null check (term between 1 and 3),
  ca1 int check (ca1 between 0 and 5),
  ca2 int check (ca2 between 0 and 5),
  ca3 int check (ca3 between 0 and 5),
  ca4 int check (ca4 between 0 and 5),
  exam int check (exam between 0 and 80),
  updated_by uuid references auth.users(id),
  updated_at timestamptz not null default now(),
  unique (student_id, subject_id, session, term)
);

create table comments (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  student_id uuid not null references students(id) on delete cascade,
  session text not null,
  term int not null check (term between 1 and 3),
  body text not null,
  status text not null default 'draft' check (status in ('draft','approved')),
  approved_by uuid references auth.users(id),
  unique (student_id, session, term)
);

create table audit_log (
  id bigint generated always as identity primary key,
  school_id uuid not null references schools(id) on delete cascade,
  actor_id uuid references auth.users(id),
  action text not null,
  table_name text not null,
  record_id uuid,
  detail jsonb,
  created_at timestamptz not null default now()
);

create or replace function is_member(sid uuid)
returns boolean language sql security definer stable set search_path = public as $$
  select exists (select 1 from school_members where user_id = auth.uid() and school_id = sid);
$$;

alter table schools enable row level security;
alter table school_members enable row level security;
alter table classes enable row level security;
alter table students enable row level security;
alter table subjects enable row level security;
alter table subject_assignments enable row level security;
alter table scores enable row level security;
alter table comments enable row level security;
alter table audit_log enable row level security;

create policy "read own school" on schools for select using (is_member(id));
create policy "read own memberships" on school_members for select using (user_id = auth.uid());
create policy "members manage classes" on classes for all using (is_member(school_id)) with check (is_member(school_id));
create policy "members manage students" on students for all using (is_member(school_id)) with check (is_member(school_id));
create policy "members manage subjects" on subjects for all using (is_member(school_id)) with check (is_member(school_id));
create policy "members manage assignments" on subject_assignments for all using (is_member(school_id)) with check (is_member(school_id));
create policy "members read scores" on scores for select using (is_member(school_id));
create policy "assigned teachers write scores" on scores for all
  using (exists (select 1 from subject_assignments a join students s on s.id = scores.student_id
    where a.teacher_id = auth.uid() and a.subject_id = scores.subject_id and a.class_id = s.class_id))
  with check (exists (select 1 from subject_assignments a join students s on s.id = scores.student_id
    where a.teacher_id = auth.uid() and a.subject_id = scores.subject_id and a.class_id = s.class_id));
create policy "members read comments" on comments for select using (is_member(school_id));
create policy "members read audit" on audit_log for select using (is_member(school_id));