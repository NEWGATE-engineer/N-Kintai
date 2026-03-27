-- ============================================================
-- NEWGATE 勤怠管理システム 初期マイグレーション
-- ============================================================

-- ------------------------------------------------------------
-- 1. rounding_units（丸め単位マスタ）
-- ------------------------------------------------------------
create table rounding_units (
  id      serial primary key,
  minutes integer      not null,
  label   varchar(50)  not null
);

comment on table  rounding_units         is '丸め単位マスタ';
comment on column rounding_units.minutes is '丸め単位(分)';
comment on column rounding_units.label   is '表示名(例: 15分刻み)';

-- 初期データ
insert into rounding_units (minutes, label) values
  (1,  '1分刻み'),
  (15, '15分刻み'),
  (30, '30分刻み'),
  (60, '60分刻み');

-- ------------------------------------------------------------
-- 2. users（ユーザー）
-- ------------------------------------------------------------
create table users (
  id          uuid         primary key default gen_random_uuid(),
  employee_no integer      not null unique,
  email       varchar(255) not null unique,
  name        varchar(100) not null,
  role        varchar(20)  not null default 'member' check (role in ('admin', 'member')),
  created_at  timestamp    not null default now(),
  updated_at  timestamp    not null default now(),
  deleted_at  timestamp
);

comment on table  users             is 'ユーザー';
comment on column users.employee_no is '社員番号(0001~) 表示時はpadStart(4,"0")で0埋め';
comment on column users.email       is 'メールアドレス';
comment on column users.name        is '氏名';
comment on column users.role        is '権限 admin=管理者 member=一般メンバー';
comment on column users.deleted_at  is '論理削除日時 NULLの場合は有効';

-- updated_at 自動更新トリガー
create or replace function update_updated_at()
returns trigger as $$
begin
  new.updated_at = now();
  return new;
end;
$$ language plpgsql;

create trigger users_updated_at
  before update on users
  for each row execute function update_updated_at();

-- ------------------------------------------------------------
-- 3. sites（現場マスタ）
-- ------------------------------------------------------------
create table sites (
  id                       uuid         primary key default gen_random_uuid(),
  name                     varchar(255) not null,
  daily_rounding_unit_id   integer      not null references rounding_units(id),
  monthly_rounding_unit_id integer      not null references rounding_units(id),
  is_hidden                boolean      not null default false,
  is_default               boolean      not null default false,
  created_at               timestamp    not null default now(),
  updated_at               timestamp    not null default now(),
  deleted_at               timestamp
);

comment on table  sites                           is '現場マスタ';
comment on column sites.name                      is '現場名';
comment on column sites.daily_rounding_unit_id    is '日単位丸めID → rounding_units';
comment on column sites.monthly_rounding_unit_id  is '月単位丸めID → rounding_units';
comment on column sites.is_hidden                 is '非表示フラグ trueの場合メンバーの現場選択に表示しない';
comment on column sites.is_default                is '初期値フラグ trueの場合メンバーの現場選択で先頭に表示';
comment on column sites.deleted_at                is '論理削除日時 NULLの場合は有効';

create trigger sites_updated_at
  before update on sites
  for each row execute function update_updated_at();

-- ------------------------------------------------------------
-- 4. user_sites（ユーザー×現場 中間テーブル）
-- ------------------------------------------------------------
create table user_sites (
  id         uuid      primary key default gen_random_uuid(),
  user_id    uuid      not null references users(id),
  site_id    uuid      not null references sites(id),
  start_date date      not null,
  end_date   date,
  created_at timestamp not null default now(),
  updated_at timestamp not null default now(),
  deleted_at timestamp
);

comment on table  user_sites            is 'ユーザー×現場 アサイン管理';
comment on column user_sites.user_id    is 'ユーザーID';
comment on column user_sites.site_id    is '現場ID';
comment on column user_sites.start_date is 'アサイン開始日';
comment on column user_sites.end_date   is 'アサイン終了日 NULLの場合は現在も稼働中';
comment on column user_sites.deleted_at is '論理削除日時 NULLの場合は有効';

create trigger user_sites_updated_at
  before update on user_sites
  for each row execute function update_updated_at();

-- ------------------------------------------------------------
-- 5. attendance_records（勤怠レコード）
-- ------------------------------------------------------------
create table attendance_records (
  id                             uuid      primary key default gen_random_uuid(),
  user_id                        uuid      not null references users(id),
  site_id                        uuid      not null references sites(id),
  work_date                      date      not null,
  start_time                     time      not null,
  end_time                       time      not null,

  -- 休憩時間（4区分）
  break_legal_general_minutes    integer   not null default 0,
  break_overtime_general_minutes integer   not null default 0,
  break_legal_night_minutes      integer   not null default 0,
  break_overtime_night_minutes   integer   not null default 0,

  -- 実働・丸め後時間
  actual_work_minutes            integer   not null,
  rounded_daily_minutes          integer   not null,

  -- 労働時間区分（実働ベース・自社勤怠用）
  legal_general_minutes          integer   not null default 0,
  overtime_general_minutes       integer   not null default 0,
  legal_night_minutes            integer   not null default 0,
  overtime_night_minutes         integer   not null default 0,

  -- 備考
  note                           text,

  created_at                     timestamp not null default now(),
  updated_at                     timestamp not null default now(),

  -- 同一ユーザー×現場×日付の重複防止
  unique (user_id, site_id, work_date)
);

comment on table  attendance_records                           is '勤怠レコード';
comment on column attendance_records.work_date                 is '勤務日';
comment on column attendance_records.start_time                is '開始時刻';
comment on column attendance_records.end_time                  is '終了時刻';
comment on column attendance_records.break_legal_general_minutes    is '法定内×一般労働帯 休憩(分)';
comment on column attendance_records.break_overtime_general_minutes is '法定外×一般労働帯 休憩(分)';
comment on column attendance_records.break_legal_night_minutes      is '法定内×深夜労働帯 休憩(分)';
comment on column attendance_records.break_overtime_night_minutes   is '法定外×深夜労働帯 休憩(分)';
comment on column attendance_records.actual_work_minutes       is '実働時間(分) 丸め前';
comment on column attendance_records.rounded_daily_minutes     is '日単位丸め後の勤怠時間(分)';
comment on column attendance_records.legal_general_minutes     is '法定内一般労働(分) 実働ベース 自社勤怠用';
comment on column attendance_records.overtime_general_minutes  is '法定外一般労働(分) 実働ベース 自社勤怠用';
comment on column attendance_records.legal_night_minutes       is '法定内深夜労働(分) 実働ベース 自社勤怠用';
comment on column attendance_records.overtime_night_minutes    is '法定外深夜労働(分) 実働ベース 自社勤怠用';
comment on column attendance_records.note                      is '備考 自由記述';

create trigger attendance_records_updated_at
  before update on attendance_records
  for each row execute function update_updated_at();

-- ------------------------------------------------------------
-- 6. monthly_closings（月次締め）
-- ------------------------------------------------------------
create table monthly_closings (
  id         uuid         primary key default gen_random_uuid(),
  user_id    uuid         not null references users(id),
  site_id    uuid         not null references sites(id),
  work_month date         not null,
  status     varchar(20)  not null default 'open' check (status in ('open', 'closed')),
  created_at timestamp    not null default now(),
  updated_at timestamp    not null default now(),

  -- 同一ユーザー×現場×年月の重複防止
  unique (user_id, site_id, work_month)
);

comment on table  monthly_closings            is '月次締め管理';
comment on column monthly_closings.work_month is '対象年月 日は常に01固定 例: 2024-01-01';
comment on column monthly_closings.status     is 'ステータス open=編集可 closed=締め済み';

create trigger monthly_closings_updated_at
  before update on monthly_closings
  for each row execute function update_updated_at();

-- ------------------------------------------------------------
-- RLS（Row Level Security）ポリシー
-- ------------------------------------------------------------

-- users
alter table users enable row level security;
create policy "管理者は全ユーザーを操作可" on users
  for all using (
    exists (select 1 from users u where u.id = auth.uid() and u.role = 'admin' and u.deleted_at is null)
  );
create policy "一般メンバーは自分のみ参照可" on users
  for select using (id = auth.uid() and deleted_at is null);

-- sites
alter table sites enable row level security;
create policy "管理者は全現場を操作可" on sites
  for all using (
    exists (select 1 from users u where u.id = auth.uid() and u.role = 'admin' and u.deleted_at is null)
  );
create policy "一般メンバーは自分のアサイン現場のみ参照可" on sites
  for select using (
    exists (
      select 1 from user_sites us
      where us.site_id = id
        and us.user_id = auth.uid()
        and us.deleted_at is null
    )
    and deleted_at is null
  );

-- attendance_records
alter table attendance_records enable row level security;
create policy "管理者は全勤怠を操作可" on attendance_records
  for all using (
    exists (select 1 from users u where u.id = auth.uid() and u.role = 'admin' and u.deleted_at is null)
  );
create policy "一般メンバーは自分の勤怠のみ操作可" on attendance_records
  for all using (user_id = auth.uid());

-- monthly_closings
alter table monthly_closings enable row level security;
create policy "管理者は全締めを操作可" on monthly_closings
  for all using (
    exists (select 1 from users u where u.id = auth.uid() and u.role = 'admin' and u.deleted_at is null)
  );
create policy "一般メンバーは自分の締めのみ参照可" on monthly_closings
  for select using (user_id = auth.uid());
