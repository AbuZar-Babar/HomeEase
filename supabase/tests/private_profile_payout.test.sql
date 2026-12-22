BEGIN;
CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SET LOCAL search_path TO public, extensions;
CREATE TEMP TABLE test_results (result text);
GRANT INSERT ON test_results TO authenticated;
INSERT INTO test_results SELECT plan(11);
INSERT INTO test_results SELECT ok(NOT has_column_privilege('authenticated', 'public.profiles', 'email', 'SELECT'), 'Authenticated lacks email grant');
INSERT INTO test_results SELECT ok(NOT has_column_privilege('authenticated', 'public.profiles', 'phone', 'SELECT'), 'Authenticated lacks phone grant');
INSERT INTO test_results SELECT ok(NOT has_column_privilege('authenticated', 'public.worker_profiles', 'payout_account_number', 'SELECT'), 'Authenticated lacks payout grant');
INSERT INTO test_results SELECT ok(NOT has_function_privilege('anon', 'public.get_private_profile(uuid)', 'EXECUTE'), 'Anonymous cannot execute private profile RPC');
INSERT INTO auth.users (id, email, raw_user_meta_data) VALUES
 ('1799abf0-5bbf-451a-aaf2-b6be30d90701', 'private-worker@example.invalid', '{"role":"worker","payout_account_number":"fixture-123"}'),
 ('1799abf0-5bbf-451a-aaf2-b6be30d90702', 'private-other@example.invalid', '{"role":"household"}');
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '1799abf0-5bbf-451a-aaf2-b6be30d90702', true);
INSERT INTO test_results SELECT throws_ok('SELECT email FROM public.profiles', '42501', NULL, 'Direct email read denied');
INSERT INTO test_results SELECT throws_ok('SELECT phone FROM public.profiles', '42501', NULL, 'Direct phone read denied');
INSERT INTO test_results SELECT throws_ok('SELECT payout_account_number FROM public.worker_profiles', '42501', NULL, 'Direct payout read denied');
INSERT INTO test_results SELECT is(public.get_private_profile('1799abf0-5bbf-451a-aaf2-b6be30d90701'), NULL::jsonb, 'Unrelated profile contact denied');
INSERT INTO test_results SELECT is(public.get_worker_payout_details('1799abf0-5bbf-451a-aaf2-b6be30d90701'), NULL::jsonb, 'Unrelated payout denied');
SELECT set_config('request.jwt.claim.sub', '1799abf0-5bbf-451a-aaf2-b6be30d90701', true);
INSERT INTO test_results SELECT is(public.get_worker_payout_details(auth.uid())->>'payout_account_number', 'fixture-123', 'Worker can read own payout');
INSERT INTO test_results SELECT is(public.get_private_profile(auth.uid())->>'email', 'private-worker@example.invalid', 'User can read own email');
INSERT INTO test_results SELECT * FROM finish();
RESET ROLE;
SELECT json_agg(result) AS test_results FROM test_results;
ROLLBACK;
