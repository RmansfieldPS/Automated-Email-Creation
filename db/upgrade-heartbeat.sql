-- Keepalive heartbeat (2026-12-08). Run once in the Supabase SQL Editor.
--
-- Why: the project paused on ~26 Nov, roughly 7 days after the 19 Nov restore,
-- even though the keepalive's read-only pings succeeded on 22 and 25 Nov. A
-- SELECT through PostgREST evidently did not reset Supabase's inactivity
-- clock. This gives the keepalive something to WRITE instead, which is real
-- database mutation rather than a read that can be served without touching
-- much of anything.
--
-- One row, one column that changes. Worst case an outsider rewrites a
-- timestamp, which costs nothing.

create table if not exists eb_heartbeat (
  id         smallint primary key default 1,
  pinged_at  timestamptz not null default now(),
  source     text,
  constraint eb_heartbeat_one_row check (id = 1)
);

insert into eb_heartbeat (id) values (1) on conflict (id) do nothing;

alter table eb_heartbeat enable row level security;

-- The keepalive runs with no user session, so these policies are for anon.
drop policy if exists eb_hb_read on eb_heartbeat;
create policy eb_hb_read on eb_heartbeat for select to anon, authenticated
  using (true);

drop policy if exists eb_hb_write on eb_heartbeat;
create policy eb_hb_write on eb_heartbeat for update to anon, authenticated
  using (id = 1) with check (id = 1);

-- Check when the project was last pinged:
--   select pinged_at, source from eb_heartbeat;
