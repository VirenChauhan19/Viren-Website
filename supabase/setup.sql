-- ============================================================
-- Visitor analytics for virenchauhan.com
--
-- Run this in your Supabase project for a new setup or to
-- enable IP collection on an existing page_views table:
--   Dashboard -> SQL Editor -> New query -> paste this file -> Run
--
-- What it creates:
--   * page_views table (one row per page view)
--   * Row Level Security so the public site key can only INSERT
--     views and only YOUR logged-in account can read them
-- ============================================================

begin;

create table if not exists public.page_views (
  id             bigint generated always as identity primary key,
  created_at     timestamptz not null default now(),

  -- Anonymous IDs generated in the browser.
  visitor_id     text not null,
  session_id     text not null,
  is_new_visitor boolean not null default false,

  path           text not null,
  referrer       text,

  browser        text,
  os             text,
  device         text,
  screen_w       integer,
  screen_h       integer,
  language       text,

  country        text,
  country_code   text,
  region         text,
  city           text,
  timezone       text,
  isp            text,

  user_agent     text
);

alter table public.page_views add column if not exists ip_address inet;

-- Supabase's hosted Data API sets CF-Connecting-IP at its Cloudflare edge.
-- Capture it at insert time so the browser cannot set the stored address.
create or replace function public.capture_page_view_ip()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  request_ip text := nullif(current_setting('request.headers', true), '')::jsonb ->> 'cf-connecting-ip';
begin
  new.ip_address := null;
  if request_ip is not null and strpos(request_ip, '/') = 0 then
    begin
      new.ip_address := request_ip::inet;
    exception when invalid_text_representation then
      new.ip_address := null;
    end;
  end if;
  return new;
end;
$$;

revoke all on function public.capture_page_view_ip() from public, anon, authenticated;

drop trigger if exists capture_page_view_ip on public.page_views;
create trigger capture_page_view_ip
  before insert on public.page_views
  for each row execute function public.capture_page_view_ip();

alter table public.page_views enable row level security;

-- The public site (anon key) may only record views: never read,
-- edit, or delete them. Length caps keep junk submissions out.
drop policy if exists "anyone can record a page view" on public.page_views;
create policy "anyone can record a page view"
  on public.page_views
  for insert
  to anon, authenticated
  with check (
    char_length(visitor_id) <= 64
    and char_length(session_id) <= 64
    and char_length(path) <= 300
    and (referrer   is null or char_length(referrer)   <= 200)
    and (user_agent is null or char_length(user_agent) <= 500)
    and (city       is null or char_length(city)       <= 120)
    and (country    is null or char_length(country)    <= 120)
  );

-- Only you can read the data. This must match the email of the
-- user you create under Authentication -> Users in Supabase.
drop policy if exists "owner can read page views" on public.page_views;
create policy "owner can read page views"
  on public.page_views
  for select
  to authenticated
  using ((auth.jwt() ->> 'email') = 'chauhan.viren08@gmail.com');

create index if not exists page_views_created_at_idx
  on public.page_views (created_at desc);

-- ------------------------------------------------------------
-- Defence in depth on the grants themselves.
--
-- The policies above are what actually protect the data, and they do work:
-- an anon request to read, update, or delete a row comes back with nothing,
-- because row level security denies by default when no policy matches.
--
-- But the anon role was still holding select, update and delete GRANTS on the
-- table, so those policies were the single thing standing between a public key
-- and the data. One careless policy edit later (a "for all", a "using (true)")
-- and there would be nothing underneath to catch it.
--
-- The browser only ever inserts. Reading is done by the owner through the
-- dashboard, which runs as the authenticated role, so anon needs nothing else.
-- Now a leak takes two independent mistakes instead of one.
revoke all on public.page_views from anon;
grant insert on public.page_views to anon;

commit;
