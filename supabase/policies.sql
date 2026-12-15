create or replace function has_role(sid uuid, r text)
returns boolean language sql security definer stable set search_path = public as $$
  select exists (select 1 from school_members where user_id = auth.uid() and school_id = sid and role = r);
$$;

alter table classes add column if not exists class_teacher_id uuid references auth.users(id);

drop policy if exists "read own school" on schools;
drop policy if exists "members manage classes" on classes;
drop policy if exists "members manage students" on students;
drop policy if exists "members manage subjects" on subjects;
drop policy if exists "members manage assignments" on subject_assignments;
drop policy if exists "members read comments" on comments;

create policy "members read school" on schools for select using (is_member(id));
create policy "admin updates school" on schools for update using (has_role(id,'admin')) with check (has_role(id,'admin'));

create policy "admin manages members" on school_members for all using (has_role(school_id,'admin')) with check (has_role(school_id,'admin'));

create policy "members read classes" on classes for select using (is_member(school_id));
create policy "admin writes classes" on classes for all using (has_role(school_id,'admin')) with check (has_role(school_id,'admin'));

create policy "members read students" on students for select using (is_member(school_id));
create policy "admin writes students" on students for all using (has_role(school_id,'admin')) with check (has_role(school_id,'admin'));

create policy "members read subjects" on subjects for select using (is_member(school_id));
create policy "admin writes subjects" on subjects for all using (has_role(school_id,'admin')) with check (has_role(school_id,'admin'));

create policy "members read assignments" on subject_assignments for select using (is_member(school_id));
create policy "admin writes assignments" on subject_assignments for all using (has_role(school_id,'admin')) with check (has_role(school_id,'admin'));

create policy "members read comments" on comments for select using (is_member(school_id));
create policy "class teacher drafts comments" on comments for all
  using (exists (select 1 from students s join classes c on c.id = s.class_id where s.id = comments.student_id and c.class_teacher_id = auth.uid()))
  with check (status = 'draft' and exists (select 1 from students s join classes c on c.id = s.class_id where s.id = comments.student_id and c.class_teacher_id = auth.uid()));
create policy "principal approves comments" on comments for update
  using (has_role(school_id,'principal')) with check (has_role(school_id,'principal'));