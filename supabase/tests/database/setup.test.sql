-- Proves the database test harness runs. Real access-rule tests arrive with each table.
begin;
create extension if not exists pgtap with schema extensions;
select plan(1);
select has_schema('public');
select * from finish();
rollback;
