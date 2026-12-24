-- Family tables are accessible only through the functions below.
create schema if not exists kuber_family;
revoke all on schema kuber_family from public, anon, authenticated;

create table if not exists kuber_family.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 50),
  admin uuid not null
);
create table if not exists kuber_family.members (
  account uuid primary key,
  family uuid not null references kuber_family.groups,
  name text not null
);
create table if not exists kuber_family.invites (
  token text primary key,
  family uuid not null references kuber_family.groups,
  inviter text not null,
  expires timestamptz not null default now() + interval '24 hours',
  used_by uuid
);
create table if not exists kuber_family.items (
  family uuid not null references kuber_family.groups,
  id text not null,
  owner uuid not null,
  author text not null,
  kind text not null check (kind in ('expense', 'bill', 'comment')),
  parent text,
  revision integer not null default 1,
  removed boolean not null default false,
  data jsonb not null,
  updated timestamptz not null default now(),
  primary key (family,id),
  foreign key (family,parent) references kuber_family.items
);
create table if not exists kuber_family.receipts (
  family uuid not null references kuber_family.groups,
  owner uuid not null,
  operation text not null,
  request jsonb not null,
  result jsonb not null,
  primary key (family, owner, operation)
);
alter table kuber_family.groups add column if not exists version bigint not null default 1;
alter table kuber_family.invites add column if not exists invited_by uuid;
-- Preserve legacy links. They did not record the issuer's account.
update kuber_family.invites set inviter='Family administrator'
  where invited_by is null and inviter<>'Family administrator';
alter table kuber_family.groups enable row level security;
alter table kuber_family.members enable row level security;
alter table kuber_family.invites enable row level security;
alter table kuber_family.items enable row level security;
alter table kuber_family.receipts enable row level security;

create or replace function kuber_family.display_name() returns text language sql stable
set search_path = '' as $$
  select coalesce(nullif(left(auth.jwt()->'user_metadata'->>'full_name', 50), ''), 'Family member')
$$;

create or replace function public.kuber_family(action text, args jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  membership kuber_family.members;
  group_row kuber_family.groups;
  invite kuber_family.invites;
  item kuber_family.items;
  receipt kuber_family.receipts;
  item_id text := args->>'id';
  operation_id text := args->>'operation';
  entry_kind text := args->>'kind';
  parent_id text := args->>'parent';
  target uuid;
  payload jsonb := args->'data';
  clean jsonb;
  result jsonb;
begin
  if actor is null then raise exception 'Sign into Kuber first'; end if;
  if args->>'actor' is distinct from actor::text then raise exception 'The active account changed'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(actor::text, 0));
  -- A previously issued access token can outlive its account.
  if not exists (select 1 from auth.users where id=actor) then
    raise exception 'This account no longer exists' using errcode='KU001';
  end if;
  if action='delete_account' then
    if args->>'confirm' is distinct from actor::text then raise exception 'Confirm account deletion'; end if;
    -- Serialize against joins, transfers and edits even in families the user left.
    for group_row in select g.* from kuber_family.groups g
      where g.admin=actor
        or exists (select 1 from kuber_family.members where family=g.id and account=actor)
        or exists (select 1 from kuber_family.items where family=g.id and owner=actor)
        or exists (select 1 from kuber_family.receipts where family=g.id and owner=actor)
        or exists (select 1 from kuber_family.invites where family=g.id and actor in (invited_by,used_by))
      order by g.id for update
    loop
      if group_row.admin=actor and exists (select 1 from kuber_family.members
          where family=group_row.id and account<>actor) then
        raise exception 'Transfer administration to another member before deleting your account';
      end if;
      delete from kuber_family.receipts r where r.family=group_row.id and
        (group_row.admin=actor or r.owner=actor or r.request->>'original_owner'=actor::text
          or exists (select 1 from kuber_family.items i where i.family=r.family and i.owner=actor
            and i.id in (r.request->>'id',r.request->>'parent')));
      delete from kuber_family.items i where i.family=group_row.id and
        (group_row.admin=actor or i.owner=actor or exists (select 1 from kuber_family.items parent
          where parent.family=i.family and parent.id=i.parent and parent.owner=actor));
      delete from kuber_family.invites where family=group_row.id
        and (group_row.admin=actor or actor in (invited_by,used_by));
      delete from kuber_family.members where family=group_row.id and account=actor;
      if group_row.admin=actor then
        delete from kuber_family.groups where id=group_row.id;
      else
        update kuber_family.groups set version=version+1 where id=group_row.id;
      end if;
    end loop;
    delete from auth.users where id=actor;
    return jsonb_build_object('deleted',true);
  end if;
  select * into membership from kuber_family.members where account=actor;

  if action in ('preview','join') then
    select * into invite from kuber_family.invites where token=args->>'token';
    if not found then raise exception 'Ask the family administrator for a fresh invite'; end if;
    select * into group_row from kuber_family.groups where id=invite.family for update;
    -- Re-read after taking the same lock as revoke and join.
    select * into invite from kuber_family.invites where token=args->>'token';
    if membership.family=group_row.id then
      return jsonb_build_object('name',group_row.name,'inviter',invite.inviter,'joined',true,
        'member_count',(select count(*) from kuber_family.members where family=group_row.id));
    end if;
    if not found or invite.expires <= now() or invite.used_by is not null then
      raise exception 'Invite expired, was revoked or was already used. Ask for a fresh invite';
    end if;
    if action='join' then
      if membership.family is not null then raise exception 'Leave your current family first'; end if;
      insert into kuber_family.members values (actor,invite.family,kuber_family.display_name());
      update kuber_family.groups set version=version+1 where id=group_row.id;
      update kuber_family.invites set used_by=actor where token=invite.token;
    end if;
    return jsonb_build_object('name',group_row.name,'inviter',invite.inviter,'joined',action='join',
      'member_count',(select count(*) from kuber_family.members where family=group_row.id));
  end if;

  if action='create' then
    if membership.family is not null then raise exception 'You already belong to a family'; end if;
    insert into kuber_family.groups(name,admin)
      values (btrim(args->>'name'),actor) returning * into group_row;
    insert into kuber_family.members values (actor,group_row.id,kuber_family.display_name());
    return jsonb_build_object('id',group_row.id);
  end if;

  if membership.family is null then
    if action='state' then return '{}'::jsonb; end if;
    raise exception 'Family access is unavailable';
  end if;
  -- Serialize mutations with membership changes and consistent snapshots.
  select * into group_row from kuber_family.groups where id=membership.family for update;
  if not exists (select 1 from kuber_family.members where account=actor and family=group_row.id)
    then if action='state' then return '{}'::jsonb; end if;
    raise exception 'Family access is unavailable';
  end if;

  if action='state' then
    if args->>'family'=group_row.id::text and args->>'version'=group_row.version::text then
      return jsonb_build_object('unchanged',true);
    end if;
    return jsonb_build_object('version',group_row.version,
      'id', group_row.id, 'name', group_row.name, 'admin', group_row.admin,
      'members', coalesce((select jsonb_agg(jsonb_build_object('id',m.account,'name',m.name) order by m.name)
        from kuber_family.members m where m.family=group_row.id),'[]'::jsonb),
      'items', coalesce((select jsonb_agg(to_jsonb(i) - 'family' order by i.updated desc)
        from kuber_family.items i where i.family=group_row.id and not i.removed
          and (i.parent is null or exists (select 1 from kuber_family.items p
            where p.family=i.family and p.id=i.parent and not p.removed))),'[]'::jsonb)
    );
  end if;
  if action='leave' then
    if group_row.admin=actor then raise exception 'Transfer administration before leaving'; end if;
    update kuber_family.groups set version=version+1 where id=group_row.id;
    delete from kuber_family.members where account=actor and family=group_row.id;
    return '{}'::jsonb;
  end if;
  if action in ('invite','invites','revoke','remove','transfer') then
    if group_row.admin<>actor then raise exception 'Only the administrator can do this'; end if;
    if action='invite' then
      insert into kuber_family.invites(token,family,inviter,invited_by)
        values (replace(gen_random_uuid()::text,'-',''),group_row.id,membership.name,actor)
        returning * into invite;
      return jsonb_build_object('token',invite.token);
    elsif action='invites' then
      return jsonb_build_object('links',coalesce((select jsonb_agg(jsonb_build_object('token',token,'expires',expires))
        from kuber_family.invites where family=group_row.id and used_by is null and expires>now()),'[]'::jsonb));
    elsif action='revoke' then
      delete from kuber_family.invites where family=group_row.id and token=args->>'token' and used_by is null;
    else
      target := (args->>'account')::uuid;
      if target is null or target=actor or not exists (select 1 from kuber_family.members
        where account=target and family=group_row.id) then raise exception 'Choose another current member'; end if;
      update kuber_family.groups set version=version+1 where id=group_row.id;
      if action='remove' then
        delete from kuber_family.members where account=target and family=group_row.id;
      else
        update kuber_family.groups set admin=target where id=group_row.id;
      end if;
    end if;
    return '{}'::jsonb;
  end if;

  if action is distinct from 'write' or args->>'family' is distinct from group_row.id::text
     or coalesce(item_id,'') !~ '^[a-f0-9]{32}$' or coalesce(operation_id,'') !~ '^[a-f0-9]{32}$'
     or entry_kind is null or entry_kind not in ('expense','bill','comment') then
    raise exception 'Invalid family operation';
  end if;
  select * into receipt from kuber_family.receipts
    where family=group_row.id and owner=actor and operation=operation_id;
  if found then
    if receipt.request<>args then raise exception 'Operation ID was reused'; end if;
    return receipt.result;
  end if;
  select * into item from kuber_family.items where family=group_row.id and id=item_id;
  if args ? 'original_owner' and (item.owner is null or args->>'original_owner' is distinct from item.owner::text)
    then return jsonb_build_object('conflict',true);
  end if;
  if item.owner is not null and (item.kind<>entry_kind or item.parent is distinct from parent_id
      or (item.owner<>actor and (group_row.admin<>actor or entry_kind='comment'
        or args->>'original_owner' is distinct from item.owner::text
        or exists (select 1 from kuber_family.members where family=group_row.id and account=item.owner))))
    then raise exception 'Only the creator or an administrator after the creator leaves can change this item';
  end if;
  -- Only a receipt for this exact revision can account for a lost response.
  -- A concurrent edit from another phone still requires an explicit decision.
  if item.removed or (coalesce(item.revision,0) is distinct from (args->>'base')::integer
    and not exists (
      select 1 from kuber_family.receipts r
      where r.family=group_row.id and r.owner=actor
        and r.operation in (select jsonb_array_elements_text(args->'previous'))
        and r.request->>'id'=item_id
        and (r.result#>>'{item,revision}')::integer=item.revision
    )) then
    return jsonb_build_object('conflict',true,'current',to_jsonb(item));
  end if;
  if coalesce((args->>'removed')::boolean,false) then
    if item.id is null then
      -- Withdrawal can arrive before a timed-out create. Block a late retry
      -- using just the item ID, without receiving the withdrawn purchase.
      if entry_kind='comment' or parent_id is not null or args->'previous' is null then
        return jsonb_build_object('conflict',true);
      end if;
      insert into kuber_family.items(family,id,owner,author,kind,removed,data)
        values(group_row.id,item_id,actor,membership.name,entry_kind,true,'{}')
        returning * into item;
    else
      update kuber_family.items set removed=true,data='{}',revision=revision+1,updated=now()
        where family=group_row.id and id=item_id returning * into item;
    end if;
    update kuber_family.items set removed=true,data='{}',revision=revision+1,updated=now()
      where family=group_row.id and parent=item_id and not removed;
    delete from kuber_family.receipts where family=group_row.id
      and (request->>'id'=item_id or request->>'parent'=item_id);
  else
    if entry_kind='comment' then
      if not exists (select 1 from kuber_family.items where family=group_row.id
        and id=parent_id and kind<>'comment' and not removed) then
        return jsonb_build_object('conflict',true);
      end if;
      if coalesce(char_length(btrim(payload->>'text')),0) not between 1 and 30
        then raise exception 'Enter a comment of up to 30 characters'; end if;
      clean := jsonb_build_object('text',btrim(payload->>'text'));
    else
      if parent_id is not null or coalesce(char_length(btrim(payload->>'label')),0) not between 1 and 512
        or coalesce((payload->>'paise')::bigint,0) not between 1 and 9007199254740991
        or coalesce(char_length(payload->>'note'),0)>500
        or coalesce(char_length(payload->>'vendor'),0)>512
        or jsonb_typeof(payload->'tags') is distinct from 'array'
        or char_length((payload->'tags')::text)>8192
        or exists (select 1 from jsonb_array_elements(payload->'tags') t where jsonb_typeof(t)<>'string')
        or (entry_kind='expense' and payload->>'date' is null)
        then raise exception 'Invalid transaction'; end if;
      clean := jsonb_build_object(
        'label',btrim(payload->>'label'),'paise',(payload->>'paise')::bigint,
        'note',coalesce(payload->>'note',''),'vendor',payload->>'vendor','tags',payload->'tags',
        'date',(payload->>'date')::date,'due',(payload->>'due')::date,'invoice',(payload->>'invoice')::date);
    end if;
    insert into kuber_family.items(family,id,owner,author,kind,parent,data)
      values(group_row.id,item_id,actor,membership.name,entry_kind,parent_id,clean)
      on conflict (family,id) do update set data=excluded.data,
        revision=kuber_family.items.revision+1,updated=now()
      returning * into item;
  end if;
  update kuber_family.groups set version=version+1 where id=group_row.id;
  result := jsonb_build_object('item',to_jsonb(item) - 'family');
  insert into kuber_family.receipts values(group_row.id,actor,operation_id,args,result);
  return result;
end
$$;
revoke all on function public.kuber_family(text,jsonb) from public, anon, authenticated;
grant execute on function public.kuber_family(text,jsonb) to authenticated;

create or replace function public.kuber_family_preview(invite_token text)
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce((select jsonb_build_object('name',g.name,'inviter',i.inviter,
      'member_count',(select count(*) from kuber_family.members where family=g.id))
    from kuber_family.invites i join kuber_family.groups g on g.id=i.family
    where i.token=invite_token and i.used_by is null and i.expires>now()),'{}'::jsonb)
$$;
revoke all on function public.kuber_family_preview(text) from public;
grant execute on function public.kuber_family_preview(text) to anon, authenticated;
