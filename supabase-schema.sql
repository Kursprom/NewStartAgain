-- СвязьКонтроль: общая база данных Supabase
-- Выполнить целиком в Supabase → SQL Editor → New query.
create extension if not exists pgcrypto;

create table if not exists public.employees (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 2 and 120),
  department text not null default '',
  extension text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.calls (
  id uuid primary key default gen_random_uuid(),
  employee_id uuid not null references public.employees(id) on delete restrict,
  counterparty text not null check (length(trim(counterparty)) between 1 and 180),
  type text not null check (type in ('Входящий','Исходящий','Внутренний')),
  call_date date not null default current_date,
  call_time time not null default localtime,
  duration integer not null default 0 check (duration between 0 and 1440),
  status text not null check (status in ('Завершён','Пропущен')),
  note text not null default '',
  created_at timestamptz not null default now()
);

create index if not exists calls_date_idx on public.calls(call_date desc);
create index if not exists calls_employee_idx on public.calls(employee_id);

alter table public.employees enable row level security;
alter table public.calls enable row level security;

drop policy if exists "authenticated users can read employees" on public.employees;
drop policy if exists "authenticated users can add employees" on public.employees;
drop policy if exists "authenticated users can update employees" on public.employees;
drop policy if exists "authenticated users can delete employees" on public.employees;
drop policy if exists "authenticated users can read calls" on public.calls;
drop policy if exists "authenticated users can add calls" on public.calls;
drop policy if exists "authenticated users can update calls" on public.calls;
drop policy if exists "authenticated users can delete calls" on public.calls;

create policy "authenticated users can read employees" on public.employees for select to authenticated using (true);
create policy "authenticated users can add employees" on public.employees for insert to authenticated with check (true);
create policy "authenticated users can update employees" on public.employees for update to authenticated using (true) with check (true);
create policy "authenticated users can delete employees" on public.employees for delete to authenticated using (true);
create policy "authenticated users can read calls" on public.calls for select to authenticated using (true);
create policy "authenticated users can add calls" on public.calls for insert to authenticated with check (true);
create policy "authenticated users can update calls" on public.calls for update to authenticated using (true) with check (true);
create policy "authenticated users can delete calls" on public.calls for delete to authenticated using (true);

grant usage on schema public to authenticated;
grant select, insert, update, delete on public.employees to authenticated;
grant select, insert, update, delete on public.calls to authenticated;

-- Демонстрационные сотрудники. Запрос можно выполнить один раз.
insert into public.employees(name,department,extension)
select v.name,v.department,v.extension from (values
 ('Александр Дмитриев','Отдел продаж','доб. 104'),
 ('Мария Кузнецова','Бухгалтерия','доб. 205'),
 ('Иван Соколов','Снабжение','доб. 118'),
 ('Елена Морозова','Отдел кадров','доб. 302'),
 ('Дмитрий Волков','Руководство','доб. 101')
) as v(name,department,extension)
where not exists(select 1 from public.employees e where e.name=v.name);

-- Включить Realtime для синхронизации открытых вкладок.
do $$ begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'calls'
  ) then alter publication supabase_realtime add table public.calls; end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'employees'
  ) then alter publication supabase_realtime add table public.employees; end if;
end $$;

-- Необязательные демонстрационные звонки. Добавляются только если журнал пуст.
do $$ declare
  a uuid; b uuid; c uuid; e uuid; f uuid;
begin
  if not exists(select 1 from public.calls) then
    select id into a from public.employees where name='Александр Дмитриев' limit 1;
    select id into b from public.employees where name='Мария Кузнецова' limit 1;
    select id into c from public.employees where name='Иван Соколов' limit 1;
    select id into e from public.employees where name='Елена Морозова' limit 1;
    select id into f from public.employees where name='Дмитрий Волков' limit 1;
    insert into public.calls(employee_id,counterparty,type,call_date,call_time,duration,status,note) values
      (a,'ООО «Вектор»','Исходящий',current_date,'09:15',12,'Завершён','Согласование поставки'),
      (b,'Банк «Развитие»','Входящий',current_date,'10:40',7,'Завершён','Уточнение платежа'),
      (c,'ИП Орлов','Исходящий',current_date-1,'11:20',18,'Завершён','Условия договора'),
      (e,'Внутренний номер 101','Внутренний',current_date-1,'13:05',4,'Завершён','Передача информации'),
      (a,'ООО «Партнёр»','Входящий',current_date-2,'14:30',0,'Пропущен',''),
      (f,'Филиал № 2','Внутренний',current_date-3,'16:10',9,'Завершён','Оперативное совещание'),
      (b,'ФНС России','Исходящий',current_date-4,'10:00',6,'Завершён','Запрос документов'),
      (c,'ТК «Логистик»','Входящий',current_date-5,'12:45',15,'Завершён','Доставка');
  end if;
end $$;
