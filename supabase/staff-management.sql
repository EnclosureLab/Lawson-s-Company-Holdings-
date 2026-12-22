-- Add owner-managed employee records without requiring employee website accounts.
-- Run once in Supabase SQL Editor. Existing employee_profiles and old task records are preserved.
create extension if not exists pgcrypto;
create table if not exists public.staff_employees (
 id uuid primary key default gen_random_uuid(),
 full_name text not null check (length(trim(full_name)) > 0),
 employment_role text not null default 'General Landscaping Crew Member',
 phone text not null default '',
 email text,
 hire_date date,
 employment_status text not null default 'Active' check (employment_status in ('Active','Inactive','Former')),
 pay_type text not null default 'Per job' check (pay_type in ('Per job','Hourly','Other')),
 default_pay_rate numeric(10,2) check (default_pay_rate is null or default_pay_rate >= 0),
 availability_days text[] not null default '{}',
 skills text not null default '',
 manager_notes text not null default '',
 legacy_user_id uuid unique references auth.users(id),
 created_by uuid references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
alter table public.employee_tasks add column if not exists staff_id uuid references public.staff_employees(id) on delete set null;
alter table public.employee_tasks alter column employee_id drop not null;
create index if not exists employee_tasks_staff_id_idx on public.employee_tasks(staff_id);
alter table public.staff_employees enable row level security;
drop policy if exists "owner manages staff records" on public.staff_employees;
create policy "owner manages staff records" on public.staff_employees for all to authenticated
using (public.is_approved_manager()) with check (public.is_approved_manager());
grant select, insert, update, delete on public.staff_employees to authenticated;

-- Import existing employee accounts into the owner-managed team list.
-- Safe to run more than once; original accounts and task records are retained.
alter table public.staff_employees add column if not exists legacy_user_id uuid references auth.users(id);
create unique index if not exists staff_employees_legacy_user_id_uidx
 on public.staff_employees(legacy_user_id) where legacy_user_id is not null;

insert into public.staff_employees
 (full_name, employment_role, employment_status, availability_days, legacy_user_id, created_at, updated_at)
select coalesce(nullif(trim(p.display_name),''),'Former employee'),
 'General Landscaping Crew Member','Active',coalesce(p.availability_days,'{}'::text[]),
 p.user_id,coalesce(p.created_at,now()),now()
from public.employee_profiles p
where p.role='employee'
on conflict (legacy_user_id) where legacy_user_id is not null do nothing;

update public.employee_tasks t
set staff_id=s.id
from public.staff_employees s
where t.employee_id=s.legacy_user_id and t.staff_id is null;

-- Store the employee's agreed percentage for each completed job record.
alter table public.employee_tasks add column if not exists employee_percentage numeric(5,2) not null default 38
 check (employee_percentage >= 0 and employee_percentage <= 100);
