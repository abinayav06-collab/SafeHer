-- SafeHer: incident reports table.
-- Run this once in your Supabase project: Dashboard -> SQL Editor -> New query -> paste -> Run.

create table if not exists public."Report" (
  id            bigint generated always as identity primary key,
  created_at    timestamptz      not null default now(),
  incident_type text             not null,
  location      text             not null default 'Unknown Location',
  description   text             not null,
  lat           double precision,
  lng           double precision
);

create index if not exists report_created_at_idx on public."Report" (created_at desc);

-- Row Level Security: the app uses the public anon key, so these rules are what protect the data.
alter table public."Report" enable row level security;

-- Anyone can read reports (needed for route safety checks and incident warnings).
drop policy if exists "Anyone can read reports" on public."Report";
create policy "Anyone can read reports"
  on public."Report" for select
  to anon, authenticated
  using (true);

-- Anyone can submit a report, but only with sensible values.
drop policy if exists "Anyone can submit reports" on public."Report";
create policy "Anyone can submit reports"
  on public."Report" for insert
  to anon, authenticated
  with check (
    char_length(incident_type) between 1 and 100
    and char_length(description) between 1 and 2000
    and char_length(location) between 1 and 500
    and (lat is null or lat between -90 and 90)
    and (lng is null or lng between -180 and 180)
  );

-- No update or delete policies: reports cannot be changed or removed from the app.
