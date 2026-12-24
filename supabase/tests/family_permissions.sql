begin;
insert into auth.users(id) values
  ('10000000-0000-4000-8000-000000000001'),
  ('10000000-0000-4000-8000-000000000002'),
  ('10000000-0000-4000-8000-000000000003');
set local role authenticated;
do $$
declare
  alice text := '10000000-0000-4000-8000-000000000001';
  bob text := '10000000-0000-4000-8000-000000000002';
  stranger text := '10000000-0000-4000-8000-000000000003';
  item_id text := repeat('a',32);
  bill_id text := repeat('b',32);
  comment_id text := repeat('c',32);
  family_id text;
  token text;
  request jsonb;
  bill jsonb;
  comment jsonb;
  snapshot jsonb;
begin
  perform set_config('request.jwt.claim.sub',alice,true);
  family_id := public.kuber_family('create',jsonb_build_object('name','Family test','actor',alice))->>'id';
  token := public.kuber_family('invite',jsonb_build_object('actor',alice))->>'token';
  assert public.kuber_family_preview(token)->>'name'='Family test';
  assert public.kuber_family_preview(token)->>'member_count'='1';
  perform set_config('request.jwt.claim.sub',bob,true);
  assert public.kuber_family('state',jsonb_build_object('actor',bob))='{}'::jsonb;
  assert public.kuber_family('preview',jsonb_build_object('actor',bob,'token',token))->>'joined'='false';
  perform public.kuber_family('join',jsonb_build_object('actor',bob,'token',token));
  perform set_config('request.jwt.claim.sub',stranger,true);
  begin
    perform public.kuber_family('join',jsonb_build_object('actor',stranger,'token',token));
    raise exception 'Expected a rejection';
  exception when raise_exception then
    if sqlerrm='Expected a rejection' then raise; end if;
  end;
  assert public.kuber_family('state',jsonb_build_object('actor',stranger))='{}'::jsonb;
  perform set_config('request.jwt.claim.sub',alice,true);
  request := jsonb_build_object('actor',alice,'family',family_id,'id',item_id,'base',0,
    'operation',repeat('d',32),'kind','expense','data',
    jsonb_build_object('label','Groceries','paise',85000,'date','2026-12-21','note','', 'tags',jsonb_build_array('groceries')));
  assert (public.kuber_family('write',request)#>>'{item,revision}')::int=1;
  assert (public.kuber_family('write',request)#>>'{item,revision}')::int=1;
  snapshot := public.kuber_family('state',jsonb_build_object('actor',alice));
  assert public.kuber_family('state',jsonb_build_object('actor',alice,'family',family_id,'version',snapshot->'version'))->>'unchanged'='true';
  assert jsonb_array_length(snapshot->'items')=1;
  assert (snapshot#>>'{items,0,data,paise}')::int=85000;
  bill := request || jsonb_build_object('id',bill_id,'operation',repeat('e',32),'kind','bill',
    'data',jsonb_build_object('label','Power','paise',12000,'due','2026-12-23','tags','[]'::jsonb));
  assert (public.kuber_family('write',bill)#>>'{item,revision}')::int=1;
  bill := bill || jsonb_build_object('base',1,'operation',repeat('f',32),
    'data',(bill->'data')||'{"date":"2026-12-21"}'::jsonb);
  assert public.kuber_family('write',bill)#>>'{item,data,date}'='2026-12-21';
  bill := bill || jsonb_build_object('base',2,'operation',repeat('1',32),
    'data',(bill->'data')-'date');
  assert public.kuber_family('write',bill)#>>'{item,data,date}' is null;
  assert public.kuber_family('write',bill || '{"base":1,"operation":"22222222222222222222222222222222"}'::jsonb)->>'conflict'='true';
  perform set_config('request.jwt.claim.sub',bob,true);
  begin
    perform public.kuber_family('write',request || jsonb_build_object('actor',bob,'base',1,'removed',true));
    raise exception 'Expected a rejection';
  exception when raise_exception then
    if sqlerrm='Expected a rejection' then raise; end if;
  end;
  comment := jsonb_build_object('actor',bob,'family',family_id,'id',comment_id,'base',0,
    'operation',repeat('3',32),'kind','comment','parent',item_id,'data',jsonb_build_object('text','Check total?'));
  assert public.kuber_family('write',comment)#>>'{item,data,text}'='Check total?';
  perform set_config('request.jwt.claim.sub',alice,true);
  begin
    perform public.kuber_family('write',comment || jsonb_build_object('actor',alice,'base',1,'removed',true));
    raise exception 'Expected a rejection';
  exception when raise_exception then
    if sqlerrm='Expected a rejection' then raise; end if;
  end;
  -- An unrelated revision cannot justify overwriting another device's work.
  request := request || jsonb_build_object('operation',repeat('4',32),'previous',jsonb_build_array(repeat('1',32)));
  assert public.kuber_family('write',request)->>'conflict'='true';
  request := request || jsonb_build_object('previous',jsonb_build_array(repeat('d',32)),
    'data',(request->'data') || jsonb_build_object('paise',70000));
  assert (public.kuber_family('write',request)#>>'{item,revision}')::int=2;
  assert (public.kuber_family('write',request)#>>'{item,data,paise}')::int=70000;
  request := (request - 'data') || jsonb_build_object('operation',repeat('5',32),
    'previous',jsonb_build_array(repeat('4',32)),'removed',true);
  assert public.kuber_family('write',request)#>>'{item,removed}'='true';
  assert public.kuber_family('write',request)#>>'{item,removed}'='true';
  snapshot := public.kuber_family('state',jsonb_build_object('actor',alice));
  assert jsonb_array_length(snapshot->'items')=1;
  -- A delayed create cannot resurrect a withdrawal that reached the server first.
  request := request || jsonb_build_object('operation',repeat('6',32),'id',repeat('7',32),
    'previous',jsonb_build_array(repeat('8',32)));
  assert public.kuber_family('write',request)#>>'{item,removed}'='true';
  request := request || jsonb_build_object('operation',repeat('8',32),'removed',false,
    'data',jsonb_build_object('label','Withdrawn','paise',100,'date','2026-12-21','tags','[]'::jsonb));
  assert public.kuber_family('write',request)->>'conflict'='true';
  begin
    perform public.kuber_family('delete_account',jsonb_build_object('actor',alice,'confirm',alice));
    raise exception 'Expected a rejection';
  exception when raise_exception then
    assert sqlerrm like 'Transfer administration%';
  end;
  perform set_config('request.jwt.claim.sub',bob,true);
  bill := bill || jsonb_build_object('id',repeat('9',32),'operation',repeat('a',32),'actor',bob,'base',0);
  perform public.kuber_family('write',bill);
  perform public.kuber_family('write',comment || jsonb_build_object('parent',bill_id,'operation',repeat('b',32),'id',repeat('0',32)));
  perform set_config('request.jwt.claim.sub',alice,true);
  bill := bill || jsonb_build_object('operation',repeat('c',32),'actor',alice,'original_owner',bob,'base',1,
    'data',(bill->'data')||'{"date":"2026-12-21"}'::jsonb);
  begin
    perform public.kuber_family('write',bill);
    raise exception 'Expected a rejection';
  exception when raise_exception then
    assert sqlerrm like 'Only the creator%';
  end;
  perform set_config('request.jwt.claim.sub',bob,true);
  perform public.kuber_family('leave',jsonb_build_object('actor',bob));
  perform set_config('request.jwt.claim.sub',alice,true);
  assert public.kuber_family('write',bill)#>>'{item,owner}'=bob;
  assert public.kuber_family('write',bill)#>>'{item,data,date}'='2026-12-21';
  begin
    perform public.kuber_family('write',comment || jsonb_build_object('actor',alice,'original_owner',bob,'parent',bill_id,'operation',repeat('a',32),'id',repeat('0',32),'base',1));
    raise exception 'Expected a rejection';
  exception when raise_exception then
    assert sqlerrm like 'Only the creator%';
  end;
  token := public.kuber_family('invite',jsonb_build_object('actor',alice))->>'token';
  perform set_config('request.jwt.claim.sub',bob,true);
  perform public.kuber_family('join',jsonb_build_object('actor',bob,'token',token));
  perform set_config('request.jwt.claim.sub',alice,true);
  bill := bill || jsonb_build_object('operation',repeat('a',32),'base',2,'removed',true);
  begin
    perform public.kuber_family('write',bill);
    raise exception 'Expected a rejection';
  exception when raise_exception then
    assert sqlerrm like 'Only the creator%';
  end;
  perform public.kuber_family('remove',jsonb_build_object('actor',alice,'account',bob));
  assert public.kuber_family('write',bill)#>>'{item,removed}'='true';
  perform set_config('request.jwt.claim.sub',bob,true);
  assert public.kuber_family('state',jsonb_build_object('actor',bob))='{}'::jsonb;
  begin
    perform public.kuber_family('delete_account',jsonb_build_object('actor',bob,'confirm',alice));
    raise exception 'Expected a rejection';
  exception when raise_exception then
    assert sqlerrm='Confirm account deletion';
  end;
  assert public.kuber_family('delete_account',jsonb_build_object('actor',bob,'confirm',bob))->>'deleted'='true';
  begin
    perform public.kuber_family('create',jsonb_build_object('actor',bob,'name','stale'));
    raise exception 'Expected a rejection';
  exception when sqlstate 'KU001' then null;
  end;
  perform set_config('request.jwt.claim.sub',alice,true);
  snapshot := public.kuber_family('state',jsonb_build_object('actor',alice));
  assert jsonb_array_length(snapshot->'items')=1 and snapshot#>>'{items,0,id}'=bill_id;
end $$;
reset role;
do $$
declare
  bob uuid := '10000000-0000-4000-8000-000000000002';
  alice text := '10000000-0000-4000-8000-000000000001';
begin
  assert not exists (select 1 from auth.users where id=bob);
  assert not exists (select 1 from kuber_family.items where owner=bob);
  assert not exists (select 1 from kuber_family.receipts where owner=bob or request->>'original_owner'=bob::text);
  assert not exists (select 1 from kuber_family.invites where used_by=bob);
  perform public.kuber_family('delete_account',jsonb_build_object('actor',alice,'confirm',alice));
  assert not exists (select 1 from kuber_family.groups where admin=alice::uuid);
end $$;
rollback;
