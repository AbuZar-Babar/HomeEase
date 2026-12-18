-- ============================================================================
-- Migration: 20261218_seed_abbottabad_dummy_data.sql
-- Description: Seeds rich Abbottabad households, workers (Verified, Pending,
--              Rejected), jobs, job applications, bookings across all statuses,
--              reviews, disputes, two-way canonical chat threads, notifications,
--              and audit logs. Fully idempotent (safe to re-run).
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 1. SEED AUTH USERS (Password for all dummy accounts: 'password123')
INSERT INTO auth.users (
    instance_id,
    id,
    aud,
    role,
    email,
    encrypted_password,
    email_confirmed_at,
    raw_app_meta_data,
    raw_user_meta_data,
    created_at,
    updated_at,
    confirmation_token,
    recovery_token,
    email_change,
    email_change_token_new
) VALUES
-- Households
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000002', 'authenticated', 'authenticated', 'malik.farhan@gmail.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Malik Farhan","role":"household","phone":"+923019876543"}'::jsonb, now() - interval '12 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000003', 'authenticated', 'authenticated', 'tariq.doc@gmail.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Dr. Tariq Mehmood","role":"household","phone":"+923335551234"}'::jsonb, now() - interval '11 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000004', 'authenticated', 'authenticated', 'saima.khan@yahoo.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Saima Khan","role":"household","phone":"+923124445566"}'::jsonb, now() - interval '10 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000005', 'authenticated', 'authenticated', 'javed.pma@gmail.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Brigadier (R) Javed","role":"household","phone":"+923007778899"}'::jsonb, now() - interval '9 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000006', 'authenticated', 'authenticated', 'bilqees.h@gmail.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Mrs. Bilqees","role":"household","phone":"+923456667788"}'::jsonb, now() - interval '8 days', now(), '', '', '', ''),
-- Workers (Verified)
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000011', 'authenticated', 'authenticated', 'amina.noor@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Amina Noor","role":"worker","phone":"+923214567890"}'::jsonb, now() - interval '15 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000012', 'authenticated', 'authenticated', 'sana.gul@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Sana Gul","role":"worker","phone":"+923339876543"}'::jsonb, now() - interval '15 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000013', 'authenticated', 'authenticated', 'hira.khan@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Hira Khan","role":"worker","phone":"+923451122334"}'::jsonb, now() - interval '14 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000014', 'authenticated', 'authenticated', 'farzana.parveen@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Farzana Parveen","role":"worker","phone":"+923023344556"}'::jsonb, now() - interval '14 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000015', 'authenticated', 'authenticated', 'nasreen.akhtar@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Nasreen Akhtar","role":"worker","phone":"+923135566778"}'::jsonb, now() - interval '13 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000016', 'authenticated', 'authenticated', 'tariq.electrician@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Tariq Mehmood","role":"worker","phone":"+923004455667"}'::jsonb, now() - interval '13 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000017', 'authenticated', 'authenticated', 'arshad.electrician@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Muhammad Arshad","role":"worker","phone":"+923225566778"}'::jsonb, now() - interval '12 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000018', 'authenticated', 'authenticated', 'gul.plumber@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Gul Zaman","role":"worker","phone":"+923336677889"}'::jsonb, now() - interval '12 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000019', 'authenticated', 'authenticated', 'sajid.plumber@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Sajid Abbasi","role":"worker","phone":"+923447788990"}'::jsonb, now() - interval '11 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000020', 'authenticated', 'authenticated', 'rashid.painter@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Rashid Minhas","role":"worker","phone":"+923018899001"}'::jsonb, now() - interval '11 days', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000021', 'authenticated', 'authenticated', 'asif.carpenter@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Asif Ali","role":"worker","phone":"+923129900112"}'::jsonb, now() - interval '10 days', now(), '', '', '', ''),
-- Workers (PendingVerification & Rejected for Admin Moderation Desk)
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000022', 'authenticated', 'authenticated', 'kamran.electrician@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Kamran Abbasi","role":"worker","phone":"+923151112244"}'::jsonb, now() - interval '1 day', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000023', 'authenticated', 'authenticated', 'shumaila.maid@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Shumaila Bibi","role":"worker","phone":"+923342223355"}'::jsonb, now() - interval '12 hours', now(), '', '', '', ''),
('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000024', 'authenticated', 'authenticated', 'naveed.plumber@homeease.com', crypt('password123', gen_salt('bf')), now(), '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Naveed Khan","role":"worker","phone":"+923453334466"}'::jsonb, now() - interval '3 days', now(), '', '', '', '')
ON CONFLICT (id) DO NOTHING;

-- 2. SEED AUTH IDENTITIES
INSERT INTO auth.identities (
    id, user_id, identity_data, provider, provider_id, last_sign_in_at, created_at, updated_at
)
SELECT
    u.id,
    u.id,
    jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true),
    'email',
    u.id::text,
    now(),
    now(),
    now()
FROM auth.users u
WHERE u.id IN (
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000003',
    '00000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000005',
    '00000000-0000-0000-0000-000000000006',
    '00000000-0000-0000-0000-000000000011',
    '00000000-0000-0000-0000-000000000012',
    '00000000-0000-0000-0000-000000000013',
    '00000000-0000-0000-0000-000000000014',
    '00000000-0000-0000-0000-000000000015',
    '00000000-0000-0000-0000-000000000016',
    '00000000-0000-0000-0000-000000000017',
    '00000000-0000-0000-0000-000000000018',
    '00000000-0000-0000-0000-000000000019',
    '00000000-0000-0000-0000-000000000020',
    '00000000-0000-0000-0000-000000000021',
    '00000000-0000-0000-0000-000000000022',
    '00000000-0000-0000-0000-000000000023',
    '00000000-0000-0000-0000-000000000024'
)
AND NOT EXISTS (
    SELECT 1 FROM auth.identities i
    WHERE i.user_id = u.id AND i.provider = 'email'
);

-- 3. ENSURE PROFILES
INSERT INTO public.profiles (id, email, phone, full_name, role) VALUES
('00000000-0000-0000-0000-000000000002', 'malik.farhan@gmail.com', '+923019876543', 'Malik Farhan', 'household'),
('00000000-0000-0000-0000-000000000003', 'tariq.doc@gmail.com', '+923335551234', 'Dr. Tariq Mehmood', 'household'),
('00000000-0000-0000-0000-000000000004', 'saima.khan@yahoo.com', '+923124445566', 'Saima Khan', 'household'),
('00000000-0000-0000-0000-000000000005', 'javed.pma@gmail.com', '+923007778899', 'Brigadier (R) Javed', 'household'),
('00000000-0000-0000-0000-000000000006', 'bilqees.h@gmail.com', '+923456667788', 'Mrs. Bilqees', 'household'),
('00000000-0000-0000-0000-000000000011', 'amina.noor@homeease.com', '+923214567890', 'Amina Noor', 'worker'),
('00000000-0000-0000-0000-000000000012', 'sana.gul@homeease.com', '+923339876543', 'Sana Gul', 'worker'),
('00000000-0000-0000-0000-000000000013', 'hira.khan@homeease.com', '+923451122334', 'Hira Khan', 'worker'),
('00000000-0000-0000-0000-000000000014', 'farzana.parveen@homeease.com', '+923023344556', 'Farzana Parveen', 'worker'),
('00000000-0000-0000-0000-000000000015', 'nasreen.akhtar@homeease.com', '+923135566778', 'Nasreen Akhtar', 'worker'),
('00000000-0000-0000-0000-000000000016', 'tariq.electrician@homeease.com', '+923004455667', 'Tariq Mehmood', 'worker'),
('00000000-0000-0000-0000-000000000017', 'arshad.electrician@homeease.com', '+923225566778', 'Muhammad Arshad', 'worker'),
('00000000-0000-0000-0000-000000000018', 'gul.plumber@homeease.com', '+923336677889', 'Gul Zaman', 'worker'),
('00000000-0000-0000-0000-000000000019', 'sajid.plumber@homeease.com', '+923447788990', 'Sajid Abbasi', 'worker'),
('00000000-0000-0000-0000-000000000020', 'rashid.painter@homeease.com', '+923018899001', 'Rashid Minhas', 'worker'),
('00000000-0000-0000-0000-000000000021', 'asif.carpenter@homeease.com', '+923129900112', 'Asif Ali', 'worker'),
('00000000-0000-0000-0000-000000000022', 'kamran.electrician@homeease.com', '+923151112244', 'Kamran Abbasi', 'worker'),
('00000000-0000-0000-0000-000000000023', 'shumaila.maid@homeease.com', '+923342223355', 'Shumaila Bibi', 'worker'),
('00000000-0000-0000-0000-000000000024', 'naveed.plumber@homeease.com', '+923453334466', 'Naveed Khan', 'worker')
ON CONFLICT (id) DO UPDATE SET
    email = EXCLUDED.email,
    phone = EXCLUDED.phone,
    full_name = EXCLUDED.full_name,
    role = EXCLUDED.role;

-- 4. WORKER PROFILES (Rich Abbottabad supply + payout accounts + moderation states)
INSERT INTO public.worker_profiles (
    id, skills, experience_years, hourly_rate, locality, bio, rating, reviews_count,
    verified, verification_status, cnic, rejection_reason,
    payout_provider, payout_account_title, payout_account_number,
    availability, latitude, longitude, profile_visibility
) VALUES
('00000000-0000-0000-0000-000000000010', ARRAY['Desi Cooking', 'Meal Prep', 'Baking', 'Traditional Biryani', 'Family Meals', 'Cook'], 4, 3000.00, 'Jhangi Syedan', 'Professional home cook with 4 years of experience preparing traditional Pakistani dishes.', 4.80, 24, true, 'Verified', '13101-1234567-1', NULL, 'Easypaisa', 'Rabia Bibi', '03111234567', '{"status": "Available today", "slots": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]}'::jsonb, 34.1750, 73.2280, true),
('00000000-0000-0000-0000-000000000011', ARRAY['Toddler Care', 'Infant Feeding', 'First Aid', 'Homework Help', 'Nanny'], 3, 2500.00, 'Mandian', 'Certified childcare assistant specialized in early child development and infant care.', 4.70, 18, true, 'Verified', '13101-2345678-2', NULL, 'JazzCash', 'Amina Noor', '03214567890', '{"status": "Available today", "slots": ["Mon", "Tue", "Wed", "Thu", "Fri"]}'::jsonb, 34.1983, 73.2425, true),
('00000000-0000-0000-0000-000000000012', ARRAY['Deep Cleaning', 'Sanitation', 'Floor Polishing', 'Window Washing', 'Kitchen Disinfection', 'Cleaner'], 5, 2200.00, 'Supply Bazaar', 'Detail-oriented cleaner specializing in deep sanitization and guest-ready home preparation.', 4.90, 36, true, 'Verified', '13101-3456789-4', NULL, 'Easypaisa', 'Sana Gul', '03339876543', '{"status": "Available today", "slots": ["Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]}'::jsonb, 34.1580, 73.2190, true),
('00000000-0000-0000-0000-000000000013', ARRAY['Dusting', 'Laundry & Ironing', 'Dishwashing', 'General Housekeeping', 'Maid'], 2, 2000.00, 'Nawan Shehr', 'Reliable general maid offering dusting, washing, ironing, and flexible chore support.', 4.60, 14, true, 'Verified', '13101-4567890-6', NULL, 'Easypaisa', 'Hira Khan', '03451122334', '{"status": "Available today", "slots": ["Mon", "Tue", "Wed", "Thu", "Fri"]}'::jsonb, 34.1620, 73.2650, true),
('00000000-0000-0000-0000-000000000014', ARRAY['Elderly Care', 'Medication Management', 'Mobility Support', 'Vital Signs Check', 'Caregiver'], 6, 3500.00, 'Mandian', 'Trained elderly companion with basic nursing background, BP monitoring, and mobility care.', 4.90, 29, true, 'Verified', '13101-5678901-8', NULL, 'Bank Transfer', 'Farzana Parveen', 'PK36HABB0001234567890123', '{"status": "Available today", "slots": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]}'::jsonb, 34.1960, 73.2410, true),
('00000000-0000-0000-0000-000000000015', ARRAY['Desi Cooking', 'Chapati & Naan', 'Dietary Restrictions', 'Continental Snacks', 'Cook'], 3, 2800.00, 'PMA Kakul Road', 'Passionate cook specializing in northern Pakistani cuisines and hygiene-certified meal prep.', 4.50, 11, true, 'Verified', '13101-6789012-4', NULL, 'JazzCash', 'Nasreen Akhtar', '03135566778', '{"status": "Available today", "slots": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]}'::jsonb, 34.1890, 73.2590, true),
('00000000-0000-0000-0000-000000000016', ARRAY['Wiring', 'Circuit Breakers', 'UPS Installation', 'Fan Repair', 'Lighting', 'Electrician'], 6, 1800.00, 'Mandian', 'Licensed domestic electrician for distribution boards, short-circuits, and home wiring.', 4.80, 28, true, 'Verified', '13101-7890123-5', NULL, 'JazzCash', 'Tariq Mehmood', '03004455667', '{"status": "Available today", "slots": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]}'::jsonb, 34.1983, 73.2425, true),
('00000000-0000-0000-0000-000000000017', ARRAY['Solar Inverters', 'Appliance Repair', 'Emergency Fixes', '3-Phase Wiring', 'Electrician'], 8, 2000.00, 'Supply Bazaar', 'Master electrician specialized in solar inverter installations, heavy load rewiring, and breakers.', 4.90, 42, true, 'Verified', '13101-8901234-7', NULL, 'Easypaisa', 'Muhammad Arshad', '03225566778', '{"status": "Available today", "slots": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]}'::jsonb, 34.1580, 73.2190, true),
('00000000-0000-0000-0000-000000000018', ARRAY['Pipe Leakage', 'Water Pump Repair', 'Sanitary Fittings', 'Geyser Maintenance', 'Plumber'], 5, 1500.00, 'Jhangi Syedan', 'Experienced plumber for urgent pipe leakages, motor pump repairs, and sanitary ware installation.', 4.70, 19, true, 'Verified', '13101-9012345-9', NULL, 'Easypaisa', 'Gul Zaman', '03336677889', '{"status": "Available today", "slots": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]}'::jsonb, 34.1750, 73.2280, true),
('00000000-0000-0000-0000-000000000019', ARRAY['PPRC Piping', 'Drainage Unclogging', 'Bathroom Renovation', 'Overhead Tanks', 'Plumber'], 7, 1700.00, 'Nawan Shehr', 'Expert plumber specializing in underground water line tracing, drainage cleaning, and tank fittings.', 4.80, 31, true, 'Verified', '13101-1122334-1', NULL, 'JazzCash', 'Sajid Abbasi', '03447788990', '{"status": "Available today", "slots": ["Mon", "Tue", "Wed", "Thu", "Fri"]}'::jsonb, 34.1620, 73.2650, true),
('00000000-0000-0000-0000-000000000020', ARRAY['Wall Emulsion', 'Exterior Weather-Sheet', 'Wood Polishing', 'Ceiling Distemper', 'Painter'], 4, 2200.00, 'Supply Bazaar', 'Professional house painter providing smooth finish walls, exterior weather-protection, and wood varnish.', 4.60, 16, true, 'Verified', '13101-2233445-3', NULL, 'Easypaisa', 'Rashid Minhas', '03018899001', '{"status": "Available today", "slots": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]}'::jsonb, 34.1580, 73.2190, true),
('00000000-0000-0000-0000-000000000021', ARRAY['Door Lock Fitting', 'Cabinet Making', 'Furniture Repair', 'Wood Polishing', 'Carpenter'], 9, 2200.00, 'Nawan Shehr', 'Skilled carpenter with 9 years of craftsmanship in door alignments, custom kitchen racks, and bed repair.', 4.80, 35, true, 'Verified', '13101-3344556-5', NULL, 'JazzCash', 'Asif Ali', '03129900112', '{"status": "Available today", "slots": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]}'::jsonb, 34.1620, 73.2650, true),
-- PendingVerification & Rejected workers for Admin Verification Desk
('00000000-0000-0000-0000-000000000022', ARRAY['Wiring', 'UPS Installation', 'Electrician'], 3, 1600.00, 'Mirpur', 'Residential electrician experienced in house wiring and inverter setups.', 0.00, 0, false, 'PendingVerification', '13101-8877665-1', NULL, 'Easypaisa', 'Kamran Abbasi', '03151112244', '{"status": "Available today", "slots": ["Mon", "Tue", "Wed", "Thu", "Fri"]}'::jsonb, 34.2110, 73.2550, true),
('00000000-0000-0000-0000-000000000023', ARRAY['Laundry & Ironing', 'Kitchen Help', 'Maid'], 4, 1800.00, 'Supply Bazaar', 'Reliable daily housekeeping and laundry specialist.', 0.00, 0, false, 'PendingVerification', '13101-4455667-2', NULL, 'JazzCash', 'Shumaila Bibi', '03342223355', '{"status": "Available today", "slots": ["Mon", "Wed", "Fri", "Sat"]}'::jsonb, 34.1595, 73.2210, true),
('00000000-0000-0000-0000-000000000024', ARRAY['Pipe Leakage', 'Plumber'], 2, 1400.00, 'Jhangi Syedan', 'General plumbing repairs.', 0.00, 0, false, 'Rejected', '13101-5566778-9', 'Blurry CNIC scan — please re-upload a clear front photo.', 'Easypaisa', 'Naveed Khan', '03453334466', '{"status": "Available today", "slots": ["Mon", "Tue"]}'::jsonb, 34.1730, 73.2260, true)
ON CONFLICT (id) DO UPDATE SET
    skills = EXCLUDED.skills,
    experience_years = EXCLUDED.experience_years,
    hourly_rate = EXCLUDED.hourly_rate,
    locality = EXCLUDED.locality,
    bio = EXCLUDED.bio,
    verified = EXCLUDED.verified,
    verification_status = EXCLUDED.verification_status,
    cnic = EXCLUDED.cnic,
    rejection_reason = EXCLUDED.rejection_reason,
    payout_provider = EXCLUDED.payout_provider,
    payout_account_title = EXCLUDED.payout_account_title,
    payout_account_number = EXCLUDED.payout_account_number,
    availability = EXCLUDED.availability,
    latitude = EXCLUDED.latitude,
    longitude = EXCLUDED.longitude,
    profile_visibility = EXCLUDED.profile_visibility;

-- 5. MARKETPLACE JOBS (6 open jobs across Abbottabad)
INSERT INTO public.jobs (id, employer_id, title, category, description, locality, latitude, longitude, date, budget, status) VALUES
('00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000002', 'Family Dinner Cook Needed', 'Cook', 'Need an experienced Desi cook for a family dinner of 8 guests. Specializing in Biryani and Karahi.', 'Mandian', 34.1983, 73.2425, CURRENT_DATE + 1, 3500.00, 'open'),
('00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000003', 'Deep House Cleaning Post-Renovation', 'Cleaner', 'Require thorough deep cleaning of a 2-storey house after paintwork. Windows, floor polishing, and kitchen.', 'Supply Bazaar', 34.1580, 73.2190, CURRENT_DATE + 2, 4500.00, 'open'),
('00000000-0000-0000-0000-000000000103', '00000000-0000-0000-0000-000000000001', 'Main DB & UPS Inverter Short Circuit Fix', 'Electrician', 'Urgent electrician needed to isolate tripping main circuit breaker and replace 2 burnt switches.', 'Mandian', 34.1983, 73.2425, CURRENT_DATE + 1, 3000.00, 'open'),
('00000000-0000-0000-0000-000000000104', '00000000-0000-0000-0000-000000000004', 'Water Motor Pump Repair & PPRC Joint', 'Plumber', 'Submersible pump motor making noise and leaking from main supply intake line.', 'Jhangi Syedan', 34.1750, 73.2280, CURRENT_DATE + 2, 2500.00, 'open'),
('00000000-0000-0000-0000-000000000105', '00000000-0000-0000-0000-000000000005', 'Elderly Mobility & Caregiver Support', 'Caregiver', 'Assistance for senior citizen with walking mobility and daily afternoon medication routine.', 'PMA Kakul Road', 34.1890, 73.2590, CURRENT_DATE + 3, 4000.00, 'open'),
('00000000-0000-0000-0000-000000000106', '00000000-0000-0000-0000-000000000006', 'Kitchen Cabinet Drawer & Hinges Overhaul', 'Carpenter', 'Three kitchen cabinet doors came off hinges. Requires realignment and new screw anchors.', 'Nawan Shehr', 34.1620, 73.2650, CURRENT_DATE + 2, 2800.00, 'open')
ON CONFLICT (id) DO NOTHING;

-- 6. JOB APPLICATIONS (Workers bidding on open marketplace jobs)
INSERT INTO public.job_applications (id, job_id, worker_id, proposed_rate, notes, status) VALUES
('00000000-0000-0000-0000-000000000151', '00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000010', 3400.00, 'I can prepare Mutton Biryani, Chicken Karahi, and fresh salad right on schedule.', 'pending'),
('00000000-0000-0000-0000-000000000152', '00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000015', 3200.00, 'Experienced in family event dinners; available all afternoon.', 'pending'),
('00000000-0000-0000-0000-000000000153', '00000000-0000-0000-0000-000000000103', '00000000-0000-0000-0000-000000000016', 2800.00, 'Located 1 km away in Mandian, available with full multimeter & breaker kit.', 'pending'),
('00000000-0000-0000-0000-000000000154', '00000000-0000-0000-0000-000000000103', '00000000-0000-0000-0000-000000000017', 3000.00, 'Can inspect both main DB and UPS inverter load balancing.', 'pending'),
('00000000-0000-0000-0000-000000000155', '00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000012', 4200.00, 'Will bring eco-friendly floor polish and glass cleaning supplies.', 'pending'),
('00000000-0000-0000-0000-000000000156', '00000000-0000-0000-0000-000000000104', '00000000-0000-0000-0000-000000000018', 2400.00, 'Have PPRC fusion welding machine and spare valve seals.', 'pending'),
('00000000-0000-0000-0000-000000000157', '00000000-0000-0000-0000-000000000106', '00000000-0000-0000-0000-000000000021', 2700.00, 'Can replace soft-close hinges and reinforce cabinet frame.', 'pending')
ON CONFLICT (id) DO NOTHING;

-- 7. BOOKINGS (All lifecycle states: pending, accepted, in_progress, completed, disputed, cancelled)
INSERT INTO public.bookings (
    id, employer_id, worker_id, category, service_date, start_time, duration_hours,
    total_amount, status, payment_method, payment_status, transaction_id, address, notes
) VALUES
('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000012', 'Cleaner', CURRENT_DATE - 4, '09:00:00', 3.0, 2200.00, 'completed', 'cash', 'confirmed', 'CASH-201', 'House 14, Lane 2, Mandian, Abbottabad', 'Deep kitchen and floor cleaning.'),
('00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000010', 'Cook', CURRENT_DATE + 2, '10:00:00', 4.0, 3000.00, 'accepted', 'easypaisa', 'unpaid', NULL, 'House 14, Lane 2, Mandian, Abbottabad', 'Traditional family dinner menu for guests.'),
('00000000-0000-0000-0000-000000000203', '00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000016', 'Electrician', CURRENT_DATE - 2, '14:00:00', 2.0, 1800.00, 'completed', 'jazzcash', 'confirmed', 'JC-991042', 'Apartment 4B, Pine Heights, Supply Bazaar', 'UPS backup wiring restoration.'),
('00000000-0000-0000-0000-000000000204', '00000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000018', 'Plumber', CURRENT_DATE + 1, '11:00:00', 2.0, 1500.00, 'pending', 'cash', 'unpaid', NULL, 'House 88, Sector 1, Jhangi Syedan', 'Geyser pilot flame inspection.'),
('00000000-0000-0000-0000-000000000205', '00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000011', 'Nanny', CURRENT_DATE, '09:00:00', 4.0, 2500.00, 'in_progress', 'easypaisa', 'payment_sent', 'EP-8841209', 'House 9, Street 4, Mandian, Abbottabad', 'Toddler care and afternoon snack prep.'),
('00000000-0000-0000-0000-000000000206', '00000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-000000000014', 'Caregiver', CURRENT_DATE - 3, '10:00:00', 4.0, 3500.00, 'completed', 'bank_transfer', 'confirmed', 'HBL-552310', 'Lane 7, PMA Kakul Road, Abbottabad', 'Senior mobility support and BP monitoring.'),
('00000000-0000-0000-0000-000000000207', '00000000-0000-0000-0000-000000000006', '00000000-0000-0000-0000-000000000020', 'Painter', CURRENT_DATE - 1, '10:00:00', 5.0, 3200.00, 'disputed', 'easypaisa', 'payment_sent', 'EP-7719204', 'House 21, Supply Bazaar, Abbottabad', 'Drawing room wall emulsion repaint.'),
('00000000-0000-0000-0000-000000000208', '00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000010', 'Cook', CURRENT_DATE - 5, '16:00:00', 3.0, 3000.00, 'completed', 'easypaisa', 'confirmed', 'EP-6632180', 'Apartment 4B, Pine Heights, Supply Bazaar', 'Weekend family dinner biryani and kebabs.'),
('00000000-0000-0000-0000-000000000209', '00000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000017', 'Electrician', CURRENT_DATE - 6, '11:00:00', 2.0, 2000.00, 'completed', 'jazzcash', 'confirmed', 'JC-4421098', 'House 88, Sector 1, Jhangi Syedan', 'Solar inverter changeover switch installation.'),
('00000000-0000-0000-0000-000000000210', '00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000021', 'Carpenter', CURRENT_DATE - 3, '13:00:00', 3.0, 2200.00, 'completed', 'cash', 'confirmed', 'CASH-210', 'House 9, Street 4, Mandian, Abbottabad', 'Main bedroom door lock & hinge alignment.'),
('00000000-0000-0000-0000-000000000211', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000013', 'Maid', CURRENT_DATE - 7, '09:00:00', 2.0, 2000.00, 'cancelled', 'easypaisa', 'refunded', 'EP-1102938', 'House 14, Lane 2, Mandian, Abbottabad', 'Weekly laundry and ironing.')
ON CONFLICT (id) DO NOTHING;

-- 8. REVIEWS (Multi-dimensional ratings on completed bookings)
INSERT INTO public.reviews (
    id, booking_id, employer_id, worker_id, rating, punctuality_rating, behavior_rating, performance_rating, comment
) VALUES
('00000000-0000-0000-0000-000000000301', '00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000012', 5, 5, 5, 5, 'Sana did an exceptional job cleaning our kitchen and windows. Highly recommended!'),
('00000000-0000-0000-0000-000000000302', '00000000-0000-0000-0000-000000000203', '00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000016', 5, 4, 5, 5, 'Tariq bhai diagnosed the UPS wiring fault immediately and fixed the tripping issue.'),
('00000000-0000-0000-0000-000000000303', '00000000-0000-0000-0000-000000000206', '00000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-000000000014', 5, 5, 5, 5, 'Farzana is very patient and caring with elderly family members.'),
('00000000-0000-0000-0000-000000000304', '00000000-0000-0000-0000-000000000208', '00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000010', 5, 5, 5, 5, 'Rabia Bibi cooked delicious biryani and kept the kitchen spotless.'),
('00000000-0000-0000-0000-000000000305', '00000000-0000-0000-0000-000000000209', '00000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000017', 5, 5, 4, 5, 'Clean solar inverter wiring and proper earthing check.'),
('00000000-0000-0000-0000-000000000306', '00000000-0000-0000-0000-000000000210', '00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000021', 5, 4, 5, 5, 'Fixed the heavy wooden door smoothly without damaging the frame.')
ON CONFLICT (id) DO NOTHING;

-- 9. DISPUTES (Open, Under Review, Resolved Refund)
INSERT INTO public.disputes (
    id, booking_id, complainant_id, respondent_id, category, description, evidence_path, status, admin_id, resolution_notes, created_at, resolved_at
) VALUES
('00000000-0000-0000-0000-000000000401', '00000000-0000-0000-0000-000000000207', '00000000-0000-0000-0000-000000000006', '00000000-0000-0000-0000-000000000020', 'Incomplete / Substandard Work', 'Second coat of emulsion on the drawing room wall was left unfinished and paint drips remain near skirting.', 'evidence_paint_401.jpg', 'open', NULL, NULL, now() - interval '6 hours', NULL),
('00000000-0000-0000-0000-000000000402', '00000000-0000-0000-0000-000000000205', '00000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-000000000004', 'Payment Not Received', 'Easypaisa transfer EP-8841209 is showing pending in my wallet; requesting admin verification.', 'evidence_receipt_402.jpg', 'under_review', NULL, NULL, now() - interval '2 hours', NULL),
('00000000-0000-0000-0000-000000000403', '00000000-0000-0000-0000-000000000211', '00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000013', 'Unprofessional Behavior / Late', 'Worker arrived over 2 hours late without prior notice; agreed to cancel and refund escrow.', 'evidence_late_403.jpg', 'resolved_refund', '00000000-0000-0000-0000-000000000099', 'Full refund authorized to household escrow wallet after schedule log check.', now() - interval '6 days', now() - interval '5 days')
ON CONFLICT (id) DO NOTHING;

-- 10. TWO-WAY CANONICAL CHAT INTERACTIONS
INSERT INTO public.chat_messages (
    id, conversation_id, booking_id, sender_id, sender_name, sender_role, recipient_id, message, is_read, created_at
) VALUES
-- Conversation: Babar Khan (...0001) <-> Rabia Bibi (...0010)
('00000000-0000-0000-0000-000000000501', 'conv_00000000-0000-0000-0000-000000000001_00000000-0000-0000-0000-000000000010', '00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000001', 'Babar Khan', 'household', '00000000-0000-0000-0000-000000000010', 'Assalam-o-Alaikum Rabia, we have 8 guests on Saturday. Can you arrive at 10 AM?', true, now() - interval '4 hours'),
('00000000-0000-0000-0000-000000000502', 'conv_00000000-0000-0000-0000-000000000001_00000000-0000-0000-0000-000000000010', '00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000010', 'Rabia Bibi', 'worker', '00000000-0000-0000-0000-000000000001', 'Wa-Alaikum-Assalam! Yes Babar sahib, I will reach Mandian by 9:50 AM. Please keep rice and spices ready.', false, now() - interval '3 hours 45 minutes'),
-- Conversation: Babar Khan (...0001) <-> Sana Gul (...0012)
('00000000-0000-0000-0000-000000000503', 'conv_00000000-0000-0000-0000-000000000001_00000000-0000-0000-0000-000000000012', '00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000001', 'Babar Khan', 'household', '00000000-0000-0000-0000-000000000012', 'Thank you Sana, the kitchen tiles look brand new!', true, now() - interval '3 days'),
('00000000-0000-0000-0000-000000000504', 'conv_00000000-0000-0000-0000-000000000001_00000000-0000-0000-0000-000000000012', '00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000012', 'Sana Gul', 'worker', '00000000-0000-0000-0000-000000000001', 'Shukriya! Anytime you need deep cleaning in Mandian, just book on HomeEase.', true, now() - interval '3 days'),
-- Conversation: Saima Khan (...0004) <-> Amina Noor (...0011)
('00000000-0000-0000-0000-000000000505', 'conv_00000000-0000-0000-0000-000000000004_00000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-000000000205', '00000000-0000-0000-0000-000000000004', 'Saima Khan', 'household', '00000000-0000-0000-0000-000000000011', 'I sent PKR 2,500 via Easypaisa (Ref EP-8841209). Please check your account.', true, now() - interval '3 hours'),
('00000000-0000-0000-0000-000000000506', 'conv_00000000-0000-0000-0000-000000000004_00000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-000000000205', '00000000-0000-0000-0000-000000000011', 'Amina Noor', 'worker', '00000000-0000-0000-0000-000000000004', 'SMS has not arrived yet, I asked Admin to double-check the transaction.', false, now() - interval '2 hours'),
-- Conversation: Malik Farhan (...0002) <-> Tariq Mehmood (...0016)
('00000000-0000-0000-0000-000000000507', 'conv_00000000-0000-0000-0000-000000000002_00000000-0000-0000-0000-000000000016', '00000000-0000-0000-0000-000000000203', '00000000-0000-0000-0000-000000000002', 'Malik Farhan', 'household', '00000000-0000-0000-0000-000000000016', 'Tariq bhai, the UPS breaker is working smoothly now. JazzCash payment sent!', true, now() - interval '2 days'),
('00000000-0000-0000-0000-000000000508', 'conv_00000000-0000-0000-0000-000000000002_00000000-0000-0000-0000-000000000016', '00000000-0000-0000-0000-000000000203', '00000000-0000-0000-0000-000000000016', 'Tariq Mehmood', 'worker', '00000000-0000-0000-0000-000000000002', 'Payment received, thank you Malik sahib!', true, now() - interval '2 days')
ON CONFLICT (id) DO NOTHING;

-- 11. NOTIFICATIONS
INSERT INTO public.notifications (
    id, user_id, title, message, type, is_read, title_urdu, message_urdu, created_at
) VALUES
('notif_seed_001', '00000000-0000-0000-0000-000000000001', 'Booking Confirmed', 'Rabia Bibi accepted your Cook booking in Mandian.', 'Booking', false, 'بکنگ کی تصدیق ہو گئی', 'رابعہ بی بی نے منڈیاں میں آپ کی بکنگ قبول کر لی ہے۔', now() - interval '5 hours'),
('notif_seed_002', '00000000-0000-0000-0000-000000000001', 'New Message from Rabia Bibi', 'I will reach Mandian by 9:50 AM. Please keep rice and spices ready.', 'Chat', false, 'رابعہ بی بی کی جانب سے نیا پیغام', 'میں صبح 9:50 تک منڈیاں پہنچ جاؤں گی۔', now() - interval '3 hours 45 minutes'),
('notif_seed_003', '00000000-0000-0000-0000-000000000010', 'New Booking Request', 'Babar Khan scheduled a 4-hour Cook session in Mandian.', 'Booking', false, 'نئی بکنگ کی درخواست', 'بابر خان نے منڈیاں میں 4 گھنٹے کے لیے بکنگ کی ہے۔', now() - interval '6 hours'),
('notif_seed_004', '00000000-0000-0000-0000-000000000004', 'Payment Receipt Sent', 'PKR 2,500 via Easypaisa (EP-8841209) placed in escrow for Amina Noor.', 'Payment', false, 'ادائیگی کی رسید بھیج دی گئی', 'آمنہ نور کے لیے 2,500 روپے ایسکرو میں بھیج دیے گئے ہیں۔', now() - interval '3 hours'),
('notif_seed_005', '00000000-0000-0000-0000-000000000011', 'Dispute Under Review', 'Admin is reviewing payment dispute for booking in Mandian.', 'Dispute', false, 'تنازعہ زیر جائزہ ہے', 'ایڈمن منڈیاں بکنگ کے ادائیگی تنازعہ کا جائزہ لے رہا ہے۔', now() - interval '2 hours'),
('notif_seed_006', '00000000-0000-0000-0000-000000000022', 'Verification Pending', 'Your NADRA CNIC (13101-8877665-1) is queued for Admin approval.', 'Verification', false, 'تصدیق زیر التواء ہے', 'آپ کا شناختی کارڈ ایڈمن کی منظوری کے لیے قطار میں ہے۔', now() - interval '1 day')
ON CONFLICT (id) DO NOTHING;

-- 12. AUDIT LOGS
INSERT INTO public.audit_logs (
    id, timestamp, action_type, title, description, actor, severity
) VALUES
('LOG-SEED-001', now() - interval '6 days', 'dispute', 'Dispute Refund Authorized', 'Dispute #00000000 adjudicated with status resolved_refund for Babar Khan vs Hira Khan.', 'Admin (admin@homeease.com)', 'info'),
('LOG-SEED-002', now() - interval '4 days', 'payment', 'Escrow Payment Settled', 'PKR 2,200 settled via Cash for Sana Gul deep cleaning in Mandian.', 'Escrow Engine', 'success'),
('LOG-SEED-003', now() - interval '3 days', 'verification', 'Worker Verification Rejected', 'Rejected verification for Naveed Khan (Plumber): Blurry CNIC scan.', 'Admin (admin@homeease.com)', 'danger'),
('LOG-SEED-004', now() - interval '2 days', 'payment', 'P2P JazzCash Confirmed', 'Tariq Mehmood confirmed receipt of PKR 1,800 (JC-991042) in Supply Bazaar.', 'Worker (Tariq Mehmood)', 'success'),
('LOG-SEED-005', now() - interval '6 hours', 'dispute', 'Dispute Filed (Incomplete / Substandard Work)', 'Mrs. Bilqees filed dispute against Rashid Minhas for drawing room paint job.', 'Household (Mrs. Bilqees)', 'warning'),
('LOG-SEED-006', now() - interval '2 hours', 'dispute', 'Payment Dispute Escalated', 'Amina Noor reported Easypaisa transfer EP-8841209 pending confirmation.', 'Worker (Amina Noor)', 'warning')
ON CONFLICT (id) DO NOTHING;
