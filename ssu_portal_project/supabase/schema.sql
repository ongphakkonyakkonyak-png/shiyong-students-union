-- SSU Student Records Portal — Supabase/PostgreSQL foundation
-- Apply in a fresh Supabase project using the SQL Editor.
-- Bootstrap the first President and General Secretary profiles manually (README).

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  role text not null default 'student' check (role in ('student','executive','president','general_secretary')),
  is_active boolean not null default false,
  can_view_students boolean not null default false,
  can_add_students boolean not null default false,
  can_edit_students boolean not null default false,
  can_delete_students boolean not null default false,
  can_export_students boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.student_records (
  id uuid primary key default gen_random_uuid(),
  student_code text not null unique,
  full_name text not null,
  education_stage text not null check (education_stage in ('School','Secondary','Higher Secondary','College','University','Alumni')),
  class_or_year text not null,
  institution text not null,
  academic_session text,
  student_email text,
  contact_number text,
  membership_status text not null default 'Active' check (membership_status in ('Active','Inactive','Alumni')),
  created_by uuid not null references public.profiles(id),
  updated_by uuid not null references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint valid_school_class check (
    education_stage <> 'School' or class_or_year in
    ('Class 6','Class 7','Class 8','Class 9','Class 10','Class 11','Class 12')
  ),
  constraint valid_college_year check (
    education_stage <> 'College' or class_or_year in ('1st Year','2nd Year','3rd Year','4th Year')
  ),
  constraint valid_university_year check (education_stage <> 'University' or length(class_or_year) > 0)
);


-- Upgrade path for an existing SSU database: extend education categories and optional contact fields.
alter table public.student_records drop constraint if exists student_records_education_stage_check;
alter table public.student_records add constraint student_records_education_stage_check
  check (education_stage in ('School','Secondary','Higher Secondary','College','University','Alumni'));
alter table public.student_records add column if not exists gender text check (gender in ('Female','Male','Other','Prefer not to say'));
alter table public.student_records add column if not exists student_email text;
alter table public.student_records add column if not exists contact_number text;
alter table public.student_records drop constraint if exists valid_school_class;
alter table public.student_records drop constraint if exists valid_college_year;
alter table public.student_records drop constraint if exists valid_university_year;

create table if not exists public.executive_access_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  requested_by uuid not null references public.profiles(id),
  requested_permissions jsonb not null default '{"can_view_students":true,"can_add_students":false,"can_edit_students":false,"can_delete_students":false,"can_export_students":false}'::jsonb,
  president_approved_by uuid references public.profiles(id),
  president_approved_at timestamptz,
  general_secretary_approved_by uuid references public.profiles(id),
  general_secretary_approved_at timestamptz,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at timestamptz not null default now(),
  constraint approvals_must_be_distinct check (
    president_approved_by is null or general_secretary_approved_by is null
    or president_approved_by <> general_secretary_approved_by
  )
);

create table if not exists public.audit_logs (
  id bigint generated always as identity primary key,
  actor_id uuid references public.profiles(id),
  action text not null,
  record_id uuid,
  details jsonb not null default '{}'::jsonb,
  occurred_at timestamptz not null default now()
);

create index if not exists student_records_name_idx on public.student_records (lower(full_name));
create index if not exists student_records_stage_idx on public.student_records (education_stage, class_or_year);
create index if not exists audit_logs_occurred_at_idx on public.audit_logs (occurred_at desc);

-- Create a basic profile for each new Auth account. New accounts do not receive executive permissions.
create or replace function public.handle_new_auth_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name, role, is_active)
  values (new.id, coalesce(new.raw_user_meta_data->>'full_name', split_part(coalesce(new.email,''),'@',1), 'SSU member'), 'student', true)
  on conflict (id) do nothing;
  return new;
end; $$;

drop trigger if exists on_auth_user_created_profile on auth.users;
create trigger on_auth_user_created_profile after insert on auth.users
for each row execute function public.handle_new_auth_user();

create or replace function public.current_profile()
returns public.profiles
language sql stable security definer
set search_path = public
as $$ select p from public.profiles p where p.id = auth.uid() and p.is_active = true $$;

create or replace function public.is_union_approver()
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.is_active = true
      and p.role in ('president','general_secretary')
  );
$$;

create or replace function public.has_student_permission(permission_name text)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.is_active = true
      and (
        p.role in ('president','general_secretary')
        or case permission_name
          when 'view' then p.can_view_students
          when 'add' then p.can_add_students
          when 'edit' then p.can_edit_students
          when 'delete' then p.can_delete_students
          when 'export' then p.can_export_students
          else false
        end
      )
  );
$$;

-- Both distinct office-holders must approve. Permissions are granted only after both approvals.
create or replace function public.approve_executive_access(request_id uuid)
returns text
language plpgsql security definer
set search_path = public
as $$
declare
  approver public.profiles;
  req public.executive_access_requests;
  approved_count integer;
begin
  select * into approver from public.profiles
    where id = auth.uid() and is_active = true
      and role in ('president','general_secretary');
  if approver.id is null then raise exception 'Only the President or General Secretary may approve access'; end if;

  select * into req from public.executive_access_requests where id = request_id for update;
  if req.id is null or req.status <> 'pending' then raise exception 'Request not found or no longer pending'; end if;

  if approver.role = 'president' then
    if req.president_approved_by is not null then raise exception 'President approval already recorded'; end if;
    update public.executive_access_requests
      set president_approved_by = approver.id, president_approved_at = now()
      where id = request_id;
  else
    if req.general_secretary_approved_by is not null then raise exception 'General Secretary approval already recorded'; end if;
    update public.executive_access_requests
      set general_secretary_approved_by = approver.id, general_secretary_approved_at = now()
      where id = request_id;
  end if;

  select * into req from public.executive_access_requests where id = request_id;
  if req.president_approved_by is not null and req.general_secretary_approved_by is not null then
    update public.profiles set
      role = 'executive', is_active = true,
      can_view_students = can_view_students or coalesce((req.requested_permissions->>'can_view_students')::boolean,false),
      can_add_students = can_add_students or coalesce((req.requested_permissions->>'can_add_students')::boolean,false),
      can_edit_students = can_edit_students or coalesce((req.requested_permissions->>'can_edit_students')::boolean,false),
      can_delete_students = can_delete_students or coalesce((req.requested_permissions->>'can_delete_students')::boolean,false),
      can_export_students = can_export_students or coalesce((req.requested_permissions->>'can_export_students')::boolean,false),
      updated_at = now()
    where id = req.user_id;
    update public.executive_access_requests set status = 'approved' where id = request_id;
    insert into public.audit_logs(actor_id,action,details)
      values (auth.uid(),'executive_access_granted',jsonb_build_object('user_id',req.user_id,'request_id',request_id,'permissions',req.requested_permissions));
    return 'approved';
  end if;
  insert into public.audit_logs(actor_id,action,details)
    values (auth.uid(),'executive_access_approval_recorded',jsonb_build_object('request_id',request_id,'approver_role',approver.role));
  return 'awaiting_second_approval';
end;
$$;

create or replace function public.write_student_audit()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    insert into public.audit_logs(actor_id,action,record_id,details)
      values(auth.uid(),'student_created',new.id,jsonb_build_object('student_code',new.student_code));
    return new;
  elsif tg_op = 'UPDATE' then
    insert into public.audit_logs(actor_id,action,record_id,details)
      values(auth.uid(),'student_updated',new.id,jsonb_build_object('student_code',new.student_code));
    return new;
  else
    insert into public.audit_logs(actor_id,action,record_id,details)
      values(auth.uid(),'student_deleted',old.id,jsonb_build_object('student_code',old.student_code));
    return old;
  end if;
end; $$;

drop trigger if exists student_record_audit on public.student_records;
create trigger student_record_audit after insert or update or delete on public.student_records
for each row execute function public.write_student_audit();

alter table public.profiles enable row level security;
alter table public.student_records enable row level security;
alter table public.executive_access_requests enable row level security;
alter table public.audit_logs enable row level security;

-- Profiles: users can read their own profile; only the two approver roles can read/manage executive profiles.
drop policy if exists profile_self_read on public.profiles;
create policy profile_self_read on public.profiles for select to authenticated using (id = auth.uid());
drop policy if exists profile_approver_read on public.profiles;
create policy profile_approver_read on public.profiles for select to authenticated using (public.is_union_approver());
-- No direct client UPDATE policy is granted on profiles: permission grants are applied only by the two-approver function.

-- Private register: each operation has its own server-enforced permission.
drop policy if exists student_select_permission on public.student_records;
create policy student_select_permission on public.student_records for select to authenticated using (public.has_student_permission('view'));
drop policy if exists student_insert_permission on public.student_records;
create policy student_insert_permission on public.student_records for insert to authenticated with check (public.has_student_permission('add') and created_by = auth.uid() and updated_by = auth.uid());
drop policy if exists student_update_permission on public.student_records;
create policy student_update_permission on public.student_records for update to authenticated using (public.has_student_permission('edit')) with check (public.has_student_permission('edit') and updated_by = auth.uid());
drop policy if exists student_delete_permission on public.student_records;
create policy student_delete_permission on public.student_records for delete to authenticated using (public.has_student_permission('delete'));

-- An account can create its own request; only approvers can view requests. Approval runs through the function above.
drop policy if exists access_request_self_insert on public.executive_access_requests;
create policy access_request_self_insert on public.executive_access_requests for insert to authenticated
with check (user_id = auth.uid() and requested_by = auth.uid());
drop policy if exists access_request_approver_read on public.executive_access_requests;
create policy access_request_approver_read on public.executive_access_requests for select to authenticated using (public.is_union_approver());

-- Audit history is readable by approvers; writes are produced by trusted database functions/triggers.
drop policy if exists audit_approver_read on public.audit_logs;
create policy audit_approver_read on public.audit_logs for select to authenticated using (public.is_union_approver());

-- Public dashboard exposes aggregate counts only, never names or individual records.
-- Recreate the view to support existing installations adding new category columns.
drop view if exists public.student_public_stats;
create view public.student_public_stats
with (security_invoker = false) as
select
  count(*) filter (where membership_status = 'Active')::bigint as total_registered,
  count(*) filter (where education_stage = 'School' and membership_status = 'Active')::bigint as school_students,
  count(*) filter (where education_stage = 'Secondary' and membership_status = 'Active')::bigint as secondary_students,
  count(*) filter (where education_stage = 'Higher Secondary' and membership_status = 'Active')::bigint as higher_secondary_students,
  count(*) filter (where education_stage = 'College' and membership_status = 'Active')::bigint as college_students,
  count(*) filter (where education_stage = 'University' and membership_status = 'Active')::bigint as university_students,
  count(*) filter (where education_stage = 'Alumni' or membership_status = 'Alumni')::bigint as alumni_students
from public.student_records;
grant select on public.student_public_stats to anon, authenticated;

-- Important: do not expose the service_role key in browser code. Use Supabase Auth and the anon key only.

-- Explicit grants complement RLS; a grant alone never bypasses the row policies.
grant select on public.profiles to authenticated;
grant select, insert on public.executive_access_requests to authenticated;
grant select, insert, update, delete on public.student_records to authenticated;
grant select on public.audit_logs to authenticated;
revoke all on function public.approve_executive_access(uuid) from public;
grant execute on function public.approve_executive_access(uuid) to authenticated;
revoke all on function public.is_union_approver() from public;
grant execute on function public.is_union_approver() to authenticated;
revoke all on function public.has_student_permission(text) from public;
grant execute on function public.has_student_permission(text) to authenticated;
