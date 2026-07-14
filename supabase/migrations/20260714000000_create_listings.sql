create table public.listings (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references auth.users(id) on delete cascade,
  google_volume_id text not null,
  title text not null check (length(btrim(title)) > 0),
  authors text[] not null default '{}',
  description text,
  publisher text,
  published_date text,
  page_count integer check (page_count is null or page_count > 0),
  categories text[] not null default '{}',
  average_rating double precision check (
    average_rating is null or average_rating between 0 and 5
  ),
  ratings_count integer check (ratings_count is null or ratings_count >= 0),
  thumbnail_url text,
  preview_url text,
  information_url text,
  isbn13 text,
  condition text not null check (condition in ('likeNew', 'good', 'fair')),
  price_cents integer not null check (price_cents > 0),
  seller_notes text not null default '',
  status text not null default 'available' check (
    status in ('available', 'reserved', 'sold', 'removed')
  ),
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

create index listings_seller_id_idx on public.listings (seller_id);
create index listings_available_created_at_idx
  on public.listings (created_at desc)
  where status = 'available';

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger listings_set_updated_at
before update on public.listings
for each row execute function public.set_updated_at();

alter table public.listings enable row level security;

revoke all on table public.listings from anon;
grant select, insert, update, delete on table public.listings to authenticated;

create policy "Authenticated users read available listings"
on public.listings
for select
to authenticated
using (status = 'available');

create policy "Sellers read their own listings"
on public.listings
for select
to authenticated
using ((select auth.uid()) is not null and seller_id = (select auth.uid()));

create policy "Sellers create their own listings"
on public.listings
for insert
to authenticated
with check ((select auth.uid()) is not null and seller_id = (select auth.uid()));

create policy "Sellers update their own listings"
on public.listings
for update
to authenticated
using ((select auth.uid()) is not null and seller_id = (select auth.uid()))
with check ((select auth.uid()) is not null and seller_id = (select auth.uid()));

create policy "Sellers delete their own listings"
on public.listings
for delete
to authenticated
using ((select auth.uid()) is not null and seller_id = (select auth.uid()));

alter publication supabase_realtime add table public.listings;
