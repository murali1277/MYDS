-- Development collaboration backend repair.
-- Restores Production-equivalent visibility and atomic publish/edit behavior.

create schema if not exists cc_opportunity_private;
revoke all on schema cc_opportunity_private from public, anon;
grant usage on schema cc_opportunity_private to authenticated;

create or replace function cc_opportunity_private.is_restricted(p_user uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.opportunity_account_restrictions
                 where user_id=p_user and is_active)
$$;

create or replace function cc_opportunity_private.can_interact(other uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select auth.uid() is not null
    and not cc_opportunity_private.is_restricted(auth.uid())
    and not cc_opportunity_private.is_restricted(other)
    and not exists (
      select 1 from public.cc_user_blocks b
      where (b.blocker_user_id=auth.uid() and b.blocked_user_id=other)
         or (b.blocked_user_id=auth.uid() and b.blocker_user_id=other)
    )
$$;

create or replace function cc_opportunity_private.is_respondent(oid uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select auth.uid() is not null and exists (
    select 1 from public.opportunity_responses r
    where r.opportunity_id=oid and r.responded_by=auth.uid()
  )
$$;

create or replace function cc_opportunity_private.publish(
  p_title text,p_lead text,p_project bigint,p_comp bigint,p_city text,
  p_brief text,p_crafts text[],p_terms uuid,p_request uuid
)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare uid uuid:=auth.uid(); oid uuid;
begin
  if uid is null or p_request is null then raise exception 'Sign in and request ID required'; end if;
  select id into oid from public.opportunities
    where created_by=uid and request_id=p_request;
  if found then return oid; end if;
  if not exists(select 1 from public.opportunity_terms_versions
    where id=p_terms and is_active and effective_at<=now()) then
    raise exception 'Review current terms';
  end if;
  if coalesce(cardinality(p_crafts),0)=0
    or exists(select 1 from unnest(p_crafts) c(k)
      where not exists(select 1 from public.crafts where craft_key=c.k and is_active))
    or not exists(select 1 from public.crafts where craft_key=p_lead and is_active) then
    raise exception 'Invalid crafts';
  end if;
  if not exists(select 1 from public.actor_profile_master_options
      where id=p_project and group_key='project_types' and is_active)
    or not exists(select 1 from public.actor_profile_master_options
      where id=p_comp and group_key='compensation' and is_active) then
    raise exception 'Invalid master options';
  end if;
  insert into public.opportunities(
    opportunity_name,lead_craft_key,project_type_id,compensation_id,
    preferred_location,brief_desc,created_by,terms_version_id,request_id
  ) values(trim(p_title),p_lead,p_project,p_comp,coalesce(p_city,''),trim(p_brief),uid,p_terms,p_request)
  on conflict(created_by,request_id) do nothing returning id into oid;
  if oid is null then
    select id into oid from public.opportunities where created_by=uid and request_id=p_request;
    return oid;
  end if;
  insert into public.opportunity_crafts(opportunity_id,craft_key)
    select oid,k from (select distinct unnest(p_crafts) k) s;
  insert into public.opportunity_terms_acceptances(opportunity_id,user_id,terms_version_id,acceptance_type)
    values(oid,uid,p_terms,'creator');
  return oid;
end
$$;

create or replace function cc_opportunity_private.edit_call(
  p_id uuid,p_title text,p_lead text,p_project bigint,p_comp bigint,
  p_city text,p_brief text,p_crafts text[],p_terms uuid
)
returns void language plpgsql security definer set search_path = ''
as $$
declare o public.opportunities%rowtype;
begin
  if auth.uid() is null then raise exception 'Sign in required'; end if;
  select * into o from public.opportunities
    where id=p_id and created_by=auth.uid() for update;
  if not found or o.status<>'published' or (o.expires_at is not null and o.expires_at<=now()) then
    raise exception 'Call unavailable';
  end if;
  if not exists(select 1 from public.opportunity_terms_versions
    where id=p_terms and is_active and effective_at<=now()) then raise exception 'Review current terms'; end if;
  if coalesce(cardinality(p_crafts),0)=0
    or exists(select 1 from unnest(p_crafts) c(k)
      where not exists(select 1 from public.crafts where craft_key=c.k and is_active))
    or not exists(select 1 from public.crafts where craft_key=p_lead and is_active) then
    raise exception 'Invalid crafts';
  end if;
  if not exists(select 1 from public.actor_profile_master_options
      where id=p_project and group_key='project_types' and is_active)
    or not exists(select 1 from public.actor_profile_master_options
      where id=p_comp and group_key='compensation' and is_active) then
    raise exception 'Invalid options';
  end if;
  if exists(select 1 from public.opportunity_responses
      where opportunity_id=p_id and not(craft_key=any(p_crafts))) then
    raise exception 'Cannot remove crafts with responses';
  end if;
  update public.opportunities set
    opportunity_name=trim(p_title),lead_craft_key=p_lead,project_type_id=p_project,
    compensation_id=p_comp,preferred_location=coalesce(p_city,''),brief_desc=trim(p_brief),
    terms_version_id=p_terms,updated_at=now()
    where id=p_id;
  insert into public.opportunity_crafts(opportunity_id,craft_key)
    select p_id,k from (select distinct unnest(p_crafts) k) s on conflict do nothing;
  delete from public.opportunity_crafts where opportunity_id=p_id and not(craft_key=any(p_crafts));
  insert into public.opportunity_terms_acceptances(opportunity_id,user_id,terms_version_id,acceptance_type)
    values(p_id,auth.uid(),p_terms,'creator') on conflict do nothing;
end
$$;

alter function cc_opportunity_private.is_restricted(uuid) owner to postgres;
alter function cc_opportunity_private.can_interact(uuid) owner to postgres;
alter function cc_opportunity_private.is_respondent(uuid) owner to postgres;
alter function cc_opportunity_private.publish(text,text,bigint,bigint,text,text,text[],uuid,uuid) owner to postgres;
alter function cc_opportunity_private.edit_call(uuid,text,text,bigint,bigint,text,text,text[],uuid) owner to postgres;

revoke all on function cc_opportunity_private.is_restricted(uuid) from public,anon;
revoke all on function cc_opportunity_private.can_interact(uuid) from public,anon;
revoke all on function cc_opportunity_private.is_respondent(uuid) from public,anon;
revoke all on function cc_opportunity_private.publish(text,text,bigint,bigint,text,text,text[],uuid,uuid) from public,anon;
revoke all on function cc_opportunity_private.edit_call(uuid,text,text,bigint,bigint,text,text,text[],uuid) from public,anon;

grant execute on function cc_opportunity_private.is_restricted(uuid) to authenticated;
grant execute on function cc_opportunity_private.can_interact(uuid) to authenticated;
grant execute on function cc_opportunity_private.is_respondent(uuid) to authenticated;
grant execute on function cc_opportunity_private.publish(text,text,bigint,bigint,text,text,text[],uuid,uuid) to authenticated;
grant execute on function cc_opportunity_private.edit_call(uuid,text,text,bigint,bigint,text,text,text[],uuid) to authenticated;

drop policy if exists cc_opp_read on public.opportunities;
create policy cc_opp_read on public.opportunities for select to authenticated
using (
  created_by=(select auth.uid())
  or (
    (
      (status='published' and (expires_at is null or expires_at>now()))
      or (status in ('closed','cancelled') and cc_opportunity_private.is_respondent(id))
    )
    and cc_opportunity_private.can_interact(created_by)
  )
);
