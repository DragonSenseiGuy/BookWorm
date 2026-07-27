create table public.listing_invalidations (
  listing_id uuid primary key,
  invalidated_at timestamp with time zone not null default now()
);

alter table public.listing_invalidations enable row level security;

revoke all on table public.listing_invalidations from anon, authenticated;
grant select on table public.listing_invalidations to authenticated;

create policy "Authenticated users read listing invalidations"
on public.listing_invalidations
for select
to authenticated
using (true);

create or replace function public.invalidate_unavailable_listing()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    insert into public.listing_invalidations (listing_id, invalidated_at)
    values (old.id, now())
    on conflict (listing_id) do update
    set invalidated_at = excluded.invalidated_at;
    return old;
  end if;

  if old.status = 'available' and new.status <> 'available' then
    insert into public.listing_invalidations (listing_id, invalidated_at)
    values (old.id, now())
    on conflict (listing_id) do update
    set invalidated_at = excluded.invalidated_at;
  end if;
  return new;
end;
$$;

create trigger listings_invalidate_unavailable
after update or delete on public.listings
for each row execute function public.invalidate_unavailable_listing();

alter publication supabase_realtime add table public.listing_invalidations;
