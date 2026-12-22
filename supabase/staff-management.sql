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
