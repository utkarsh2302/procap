-- Text made only of white space (spaces, newlines, tabs) is refused everywhere people write free text.
begin;
create extension if not exists pgtap with schema extensions;
select plan(5);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '910000000001', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true);
insert into public.posts (id, author_id, body) values
  ('10000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'Plots');

select throws_ok(
  format($$insert into public.posts (author_id, body) values ('a0000000-0000-0000-0000-000000000001', %L)$$, e'\n\t \n'),
  '23514', null, 'a post of only newlines and tabs is refused'
);
select throws_ok(
  format($$insert into public.post_comments (post_id, author_id, body) values ('10000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', %L)$$, e'\n\n'),
  '23514', null, 'a comment of only newlines is refused'
);
select throws_ok(
  format($$update public.profiles set full_name = %L$$, e'\t'),
  '23514', null, 'a name of only a tab is refused'
);
select throws_ok(
  format($$update public.profiles set company_name = %L$$, e'\n'),
  '23514', null, 'a company name of only a newline is refused'
);
select lives_ok(
  format($$insert into public.posts (author_id, body) values ('a0000000-0000-0000-0000-000000000001', %L)$$, e'\nनया प्रोजेक्ट\n'),
  'text with real characters around newlines is fine'
);

select * from finish();
rollback;
