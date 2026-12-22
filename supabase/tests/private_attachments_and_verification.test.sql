-- Run against a disposable Supabase project after applying migrations.
-- Storage rows here are synthetic metadata and the transaction rolls back.
BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SET LOCAL search_path TO public, extensions;
SELECT plan(14);

INSERT INTO auth.users (id, email, raw_user_meta_data)
VALUES
    ('0899abf0-5bbf-451a-aaf2-b6be30d90701', 'worker-attachment-test@example.invalid',
     '{"role":"worker","cnic":"synthetic-fixture","payout_provider":"Synthetic"}'),
    ('0899abf0-5bbf-451a-aaf2-b6be30d90702', 'participant-attachment-test@example.invalid',
     '{"role":"household"}'),
    ('0899abf0-5bbf-451a-aaf2-b6be30d90703', 'unrelated-attachment-test@example.invalid',
     '{"role":"admin"}'),
    ('0899abf0-5bbf-451a-aaf2-b6be30d90704', 'admin-attachment-test@example.invalid',
     '{"role":"household"}');

UPDATE public.profiles SET role = 'admin' WHERE id = '0899abf0-5bbf-451a-aaf2-b6be30d90704';
SELECT is((SELECT role FROM public.profiles WHERE id = '0899abf0-5bbf-451a-aaf2-b6be30d90703'),
    'household', 'Public signup provisions only marketplace roles');
SELECT is((SELECT count(*) FROM storage.buckets
    WHERE id IN ('verification-docs', 'receipts', 'disputes', 'chat-attachments') AND NOT public),
    4::bigint, 'The four attachment buckets are private');

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '0899abf0-5bbf-451a-aaf2-b6be30d90701', true);
SELECT is((SELECT payout_provider FROM public.worker_profiles WHERE id = auth.uid()), 'Synthetic',
    'Worker signup retains payout configuration');
SELECT is(public.get_worker_verification_details(auth.uid())->>'cnic', 'synthetic-fixture',
    'Worker can see their own verification details');
SELECT throws_ok('SELECT cnic FROM public.worker_profiles', '42501', NULL, 'Direct CNIC read is denied');
SELECT throws_ok('UPDATE public.profiles SET role = ''admin'' WHERE id = auth.uid()',
    '42501', 'Profile identity cannot be changed', 'Client cannot change its role');
SELECT throws_ok('UPDATE public.worker_profiles SET verified = true WHERE id = auth.uid()',
    '42501', 'Worker verification must be managed by an administrator', 'Worker approval requires admin');

INSERT INTO storage.objects (bucket_id, name)
VALUES
    ('verification-docs', '0899abf0-5bbf-451a-aaf2-b6be30d90701/identity-attachment-test.png'),
    ('chat-attachments', '0899abf0-5bbf-451a-aaf2-b6be30d90701/chat-attachment-test.png');
UPDATE public.worker_profiles SET cnic_doc_url =
    'verification-docs/0899abf0-5bbf-451a-aaf2-b6be30d90701/identity-attachment-test.png'
WHERE id = auth.uid();
INSERT INTO public.chat_messages
    (conversation_id, sender_id, sender_name, sender_role, recipient_id, message, attachment_url)
VALUES
    ('synthetic-attachment-policy-test', auth.uid(), 'Fixture worker', 'worker',
     '0899abf0-5bbf-451a-aaf2-b6be30d90702', 'Synthetic attachment',
     'chat-attachments/0899abf0-5bbf-451a-aaf2-b6be30d90701/chat-attachment-test.png');

SELECT set_config('request.jwt.claim.sub', '0899abf0-5bbf-451a-aaf2-b6be30d90702', true);
SELECT is((SELECT count(*) FROM storage.objects WHERE bucket_id = 'chat-attachments'
    AND name = '0899abf0-5bbf-451a-aaf2-b6be30d90701/chat-attachment-test.png'),
    1::bigint, 'Chat recipient can access the shared attachment');
SELECT is(public.get_worker_verification_details('0899abf0-5bbf-451a-aaf2-b6be30d90701'),
    NULL::jsonb, 'A nonadmin cannot access another worker verification details');

SELECT set_config('request.jwt.claim.sub', '0899abf0-5bbf-451a-aaf2-b6be30d90703', true);
SELECT is((SELECT count(*) FROM storage.objects WHERE bucket_id IN ('verification-docs', 'chat-attachments')
    AND name IN ('0899abf0-5bbf-451a-aaf2-b6be30d90701/identity-attachment-test.png',
                 '0899abf0-5bbf-451a-aaf2-b6be30d90701/chat-attachment-test.png')),
    0::bigint, 'An unrelated account cannot read private fixture objects');

SELECT set_config('request.jwt.claim.sub', '0899abf0-5bbf-451a-aaf2-b6be30d90704', true);
SELECT is(public.get_worker_verification_details('0899abf0-5bbf-451a-aaf2-b6be30d90701')->>'cnic_doc_url',
    'verification-docs/0899abf0-5bbf-451a-aaf2-b6be30d90701/identity-attachment-test.png',
    'Admin can resolve a worker verification document');
UPDATE public.worker_profiles SET verified = true, verification_status = 'Verified'
WHERE id = '0899abf0-5bbf-451a-aaf2-b6be30d90701';
SELECT ok((SELECT verified FROM public.worker_profiles WHERE id = '0899abf0-5bbf-451a-aaf2-b6be30d90701'),
    'Admin approval succeeds');

SELECT set_config('request.jwt.claim.sub', '0899abf0-5bbf-451a-aaf2-b6be30d90702', true);
INSERT INTO storage.objects (bucket_id, name)
VALUES ('receipts', '0899abf0-5bbf-451a-aaf2-b6be30d90702/receipt-attachment-test.png');
INSERT INTO public.bookings
    (id, employer_id, worker_id, service_date, start_time, total_amount, address, receipt_url)
VALUES (
    '0899abf0-5bbf-451a-aaf2-b6be30d90705', auth.uid(), '0899abf0-5bbf-451a-aaf2-b6be30d90701',
    current_date, '12:00', 100, 'Synthetic address',
    '0899abf0-5bbf-451a-aaf2-b6be30d90702/receipt-attachment-test.png'
);

SELECT set_config('request.jwt.claim.sub', '0899abf0-5bbf-451a-aaf2-b6be30d90701', true);
INSERT INTO public.disputes (booking_id, complainant_id, respondent_id, category, description, evidence_path)
VALUES
    ('0899abf0-5bbf-451a-aaf2-b6be30d90705', auth.uid(), '0899abf0-5bbf-451a-aaf2-b6be30d90702',
     'Payment', 'Valid receipt', '0899abf0-5bbf-451a-aaf2-b6be30d90702/receipt-attachment-test.png'),
    ('0899abf0-5bbf-451a-aaf2-b6be30d90705', auth.uid(), '0899abf0-5bbf-451a-aaf2-b6be30d90702',
     'Payment', 'Blank evidence', '');

SELECT is((SELECT evidence_path FROM public.disputes WHERE booking_id = '0899abf0-5bbf-451a-aaf2-b6be30d90705'
    AND description = 'Valid receipt'),
    'receipts/0899abf0-5bbf-451a-aaf2-b6be30d90702/receipt-attachment-test.png',
    'A booking party can cite the linked receipt in a payment dispute');
SELECT is((SELECT count(*) FROM public.disputes WHERE booking_id = '0899abf0-5bbf-451a-aaf2-b6be30d90705'
    AND description = 'Blank evidence' AND evidence_path IS NULL),
    1::bigint, 'Blank evidence is normalized to NULL');

RESET ROLE;
SELECT * FROM finish();
ROLLBACK;
