-- ============================================================================
-- Migration: 20261216_live_escrow_admin_notifications.sql
-- Description: Live P2P escrow columns/constraints, worker verification status & CNIC,
--              disputes widening, audit_logs & notifications tables, storage buckets,
--              admin RLS policies, and admin account seed.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================================
-- 1. BOOKINGS: Escrow receipt/transaction tracking & widened CHECK constraints
-- ============================================================================
ALTER TABLE public.bookings
    ADD COLUMN IF NOT EXISTS receipt_url TEXT,
    ADD COLUMN IF NOT EXISTS transaction_id TEXT;

DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT c.conname
        FROM pg_constraint c
        JOIN pg_class t ON t.oid = c.conrelid
        JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = 'public'
          AND t.relname = 'bookings'
          AND c.contype = 'c'
          AND (
              c.conname = 'bookings_payment_method_check'
              OR pg_get_constraintdef(c.oid) ILIKE '%payment_method%'
          )
    LOOP
        EXECUTE format('ALTER TABLE public.bookings DROP CONSTRAINT IF EXISTS %I', r.conname);
    END LOOP;

    FOR r IN
        SELECT c.conname
        FROM pg_constraint c
        JOIN pg_class t ON t.oid = c.conrelid
        JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = 'public'
          AND t.relname = 'bookings'
          AND c.contype = 'c'
          AND (
              c.conname = 'bookings_payment_status_check'
              OR pg_get_constraintdef(c.oid) ILIKE '%payment_status%'
          )
    LOOP
        EXECUTE format('ALTER TABLE public.bookings DROP CONSTRAINT IF EXISTS %I', r.conname);
    END LOOP;
END $$;

ALTER TABLE public.bookings
    ADD CONSTRAINT bookings_payment_method_check
    CHECK (payment_method IN ('cash', 'easypaisa', 'jazzcash', 'bank_transfer', 'stripe', 'p2p_transfer'));

ALTER TABLE public.bookings
    ADD CONSTRAINT bookings_payment_status_check
    CHECK (payment_status IN ('unpaid', 'submitted', 'payment_sent', 'confirmed', 'disputed', 'refunded'));

-- ============================================================================
-- 2. WORKER_PROFILES: verification_status & cnic
-- ============================================================================
ALTER TABLE public.worker_profiles
    ADD COLUMN IF NOT EXISTS verification_status TEXT NOT NULL DEFAULT 'PendingVerification',
    ADD COLUMN IF NOT EXISTS cnic TEXT;

UPDATE public.worker_profiles
SET verification_status = 'Verified'
WHERE verified = true
  AND (verification_status IS NULL OR verification_status = 'PendingVerification');

-- ============================================================================
-- 3. DISPUTES: Ensure table exists, add admin_id, widen status CHECK, enable RLS
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.disputes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id UUID NOT NULL REFERENCES public.bookings(id) ON DELETE CASCADE,
    complainant_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    respondent_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    category TEXT NOT NULL,
    description TEXT NOT NULL,
    evidence_path TEXT,
    admin_id TEXT,
    status TEXT NOT NULL DEFAULT 'open',
    resolution_notes TEXT,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    resolved_at TIMESTAMPTZ
);

ALTER TABLE public.disputes
    ADD COLUMN IF NOT EXISTS admin_id TEXT,
    ADD COLUMN IF NOT EXISTS evidence_path TEXT;

DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT c.conname
        FROM pg_constraint c
        JOIN pg_class t ON t.oid = c.conrelid
        JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = 'public'
          AND t.relname = 'disputes'
          AND c.contype = 'c'
          AND (
              c.conname = 'disputes_status_check'
              OR pg_get_constraintdef(c.oid) ILIKE '%status%'
          )
    LOOP
        EXECUTE format('ALTER TABLE public.disputes DROP CONSTRAINT IF EXISTS %I', r.conname);
    END LOOP;
END $$;

ALTER TABLE public.disputes
    ADD CONSTRAINT disputes_status_check
    CHECK (status IN ('open', 'under_review', 'resolved', 'resolved_refund', 'resolved_payout', 'dismissed'));

CREATE INDEX IF NOT EXISTS idx_disputes_booking_id ON public.disputes(booking_id);
CREATE INDEX IF NOT EXISTS idx_disputes_complainant_id ON public.disputes(complainant_id);
CREATE INDEX IF NOT EXISTS idx_disputes_respondent_id ON public.disputes(respondent_id);
CREATE INDEX IF NOT EXISTS idx_disputes_status ON public.disputes(status);

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_proc p
        JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'public' AND p.proname = 'touch_updated_at'
    ) THEN
        DROP TRIGGER IF EXISTS touch_disputes_updated_at ON public.disputes;
        CREATE TRIGGER touch_disputes_updated_at
            BEFORE UPDATE ON public.disputes
            FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();
    END IF;
END $$;

ALTER TABLE public.disputes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Disputes viewable by involved parties" ON public.disputes;
CREATE POLICY "Disputes viewable by involved parties"
    ON public.disputes FOR SELECT
    TO authenticated
    USING (
        (SELECT auth.uid()) = complainant_id
        OR (SELECT auth.uid()) = respondent_id
        OR EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    );

DROP POLICY IF EXISTS "Users can create disputes as complainant" ON public.disputes;
CREATE POLICY "Users can create disputes as complainant"
    ON public.disputes FOR INSERT
    TO authenticated
    WITH CHECK ((SELECT auth.uid()) = complainant_id);

DROP POLICY IF EXISTS "Admin or complainant can update disputes" ON public.disputes;
CREATE POLICY "Admin or complainant can update disputes"
    ON public.disputes FOR UPDATE
    TO authenticated
    USING (
        (SELECT auth.uid()) = complainant_id
        OR EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    )
    WITH CHECK (
        (SELECT auth.uid()) = complainant_id
        OR EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    );

-- ============================================================================
-- 4. AUDIT_LOGS
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.audit_logs (
    id TEXT PRIMARY KEY,
    timestamp TIMESTAMPTZ NOT NULL DEFAULT now(),
    action_type TEXT NOT NULL,
    title TEXT NOT NULL,
    description TEXT NOT NULL,
    actor TEXT NOT NULL,
    severity TEXT NOT NULL DEFAULT 'info',
    metadata JSONB
);

CREATE INDEX IF NOT EXISTS idx_audit_logs_timestamp ON public.audit_logs(timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_audit_logs_action_type ON public.audit_logs(action_type);

ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- 5. NOTIFICATIONS
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.notifications (
    id TEXT PRIMARY KEY,
    user_id TEXT,
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    type TEXT NOT NULL DEFAULT 'System',
    is_read BOOLEAN NOT NULL DEFAULT false,
    title_urdu TEXT,
    message_urdu TEXT,
    metadata JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_notifications_user_id_created_at
    ON public.notifications(user_id, created_at DESC);

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- 6. STORAGE BUCKETS & OBJECT RLS POLICIES ('receipts', 'disputes')
-- ============================================================================
INSERT INTO storage.buckets (id, name, public)
VALUES
    ('receipts', 'receipts', true),
    ('disputes', 'disputes', true)
ON CONFLICT (id) DO UPDATE SET public = true;

DROP POLICY IF EXISTS "Public read access for receipts and disputes" ON storage.objects;
CREATE POLICY "Public read access for receipts and disputes"
    ON storage.objects FOR SELECT
    TO public
    USING (bucket_id IN ('receipts', 'disputes'));

DROP POLICY IF EXISTS "Authenticated upload access for receipts and disputes" ON storage.objects;
CREATE POLICY "Authenticated upload access for receipts and disputes"
    ON storage.objects FOR INSERT
    TO authenticated
    WITH CHECK (bucket_id IN ('receipts', 'disputes'));

DROP POLICY IF EXISTS "Authenticated update access for receipts and disputes" ON storage.objects;
CREATE POLICY "Authenticated update access for receipts and disputes"
    ON storage.objects FOR UPDATE
    TO authenticated
    USING (bucket_id IN ('receipts', 'disputes'))
    WITH CHECK (bucket_id IN ('receipts', 'disputes'));

-- ============================================================================
-- 7. ADMIN RLS POLICIES (bookings, worker_profiles, disputes, audit_logs, notifications)
-- ============================================================================

-- 7.1 bookings
DROP POLICY IF EXISTS "Admin can view all bookings" ON public.bookings;
CREATE POLICY "Admin can view all bookings"
    ON public.bookings FOR SELECT
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    );

DROP POLICY IF EXISTS "Admin can update all bookings" ON public.bookings;
CREATE POLICY "Admin can update all bookings"
    ON public.bookings FOR UPDATE
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    );

-- 7.2 worker_profiles
DROP POLICY IF EXISTS "Admin can view all worker profiles" ON public.worker_profiles;
CREATE POLICY "Admin can view all worker profiles"
    ON public.worker_profiles FOR SELECT
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    );

DROP POLICY IF EXISTS "Admin can update all worker profiles" ON public.worker_profiles;
CREATE POLICY "Admin can update all worker profiles"
    ON public.worker_profiles FOR UPDATE
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    );

-- 7.3 disputes
DROP POLICY IF EXISTS "Admin can view all disputes" ON public.disputes;
CREATE POLICY "Admin can view all disputes"
    ON public.disputes FOR SELECT
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    );

DROP POLICY IF EXISTS "Admin can update all disputes" ON public.disputes;
CREATE POLICY "Admin can update all disputes"
    ON public.disputes FOR UPDATE
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    );

-- 7.4 audit_logs
DROP POLICY IF EXISTS "Admin can view audit logs" ON public.audit_logs;
CREATE POLICY "Admin can view audit logs"
    ON public.audit_logs FOR SELECT
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    );

DROP POLICY IF EXISTS "Admin can insert audit logs" ON public.audit_logs;
CREATE POLICY "Admin can insert audit logs"
    ON public.audit_logs FOR INSERT
    TO authenticated
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    );

-- 7.5 notifications
DROP POLICY IF EXISTS "Admin can view all notifications" ON public.notifications;
CREATE POLICY "Admin can view all notifications"
    ON public.notifications FOR SELECT
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    );

DROP POLICY IF EXISTS "Admin can insert notifications" ON public.notifications;
CREATE POLICY "Admin can insert notifications"
    ON public.notifications FOR INSERT
    TO authenticated
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    );

DROP POLICY IF EXISTS "Admin can update all notifications" ON public.notifications;
CREATE POLICY "Admin can update all notifications"
    ON public.notifications FOR UPDATE
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = (SELECT auth.uid())
              AND p.role = 'admin'
        )
    );

DROP POLICY IF EXISTS "Users can view own or broadcast notifications" ON public.notifications;
CREATE POLICY "Users can view own or broadcast notifications"
    ON public.notifications FOR SELECT
    TO authenticated
    USING (user_id IS NULL OR user_id = (SELECT auth.uid())::text);

DROP POLICY IF EXISTS "Authenticated users can insert notifications" ON public.notifications;
CREATE POLICY "Authenticated users can insert notifications"
    ON public.notifications FOR INSERT
    TO authenticated
    WITH CHECK (true);

DROP POLICY IF EXISTS "Users can update own notifications" ON public.notifications;
CREATE POLICY "Users can update own notifications"
    ON public.notifications FOR UPDATE
    TO authenticated
    USING (user_id IS NULL OR user_id = (SELECT auth.uid())::text)
    WITH CHECK (user_id IS NULL OR user_id = (SELECT auth.uid())::text);

-- ============================================================================
-- 8. SEED REAL ADMIN ACCOUNT (admin@homeease.com)
-- ============================================================================
DO $$
DECLARE
    v_admin_id UUID;
    v_encrypted_pw TEXT;
BEGIN
    SET LOCAL search_path = public, auth, extensions;

    SELECT id INTO v_admin_id
    FROM auth.users
    WHERE email = 'admin@homeease.com'
    LIMIT 1;

    v_encrypted_pw := crypt('admin123', gen_salt('bf'));

    IF v_admin_id IS NULL THEN
        v_admin_id := '00000000-0000-0000-0000-000000000099'::uuid;
        IF EXISTS (SELECT 1 FROM auth.users WHERE id = v_admin_id) THEN
            v_admin_id := gen_random_uuid();
        END IF;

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
        ) VALUES (
            '00000000-0000-0000-0000-000000000000',
            v_admin_id,
            'authenticated',
            'authenticated',
            'admin@homeease.com',
            v_encrypted_pw,
            now(),
            '{"provider":"email","providers":["email"]}'::jsonb,
            '{"full_name":"System Administrator","role":"admin","phone":"+923009999999"}'::jsonb,
            now(),
            now(),
            '',
            '',
            '',
            ''
        );
    ELSE
        UPDATE auth.users
        SET
            encrypted_password = COALESCE(NULLIF(encrypted_password, ''), v_encrypted_pw),
            email_confirmed_at = COALESCE(email_confirmed_at, now()),
            raw_app_meta_data = COALESCE(raw_app_meta_data, '{"provider":"email","providers":["email"]}'::jsonb),
            raw_user_meta_data = COALESCE(raw_user_meta_data, '{}'::jsonb) || '{"full_name":"System Administrator","role":"admin","phone":"+923009999999"}'::jsonb,
            updated_at = now()
        WHERE id = v_admin_id;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM auth.identities
        WHERE user_id = v_admin_id AND provider = 'email'
    ) THEN
        INSERT INTO auth.identities (
            id,
            user_id,
            identity_data,
            provider,
            provider_id,
            last_sign_in_at,
            created_at,
            updated_at
        ) VALUES (
            gen_random_uuid(),
            v_admin_id,
            jsonb_build_object(
                'sub', v_admin_id::text,
                'email', 'admin@homeease.com',
                'email_verified', true
            ),
            'email',
            v_admin_id::text,
            now(),
            now(),
            now()
        );
    END IF;

    INSERT INTO public.profiles (id, email, phone, full_name, role)
    VALUES (
        v_admin_id,
        'admin@homeease.com',
        '+923009999999',
        'System Administrator',
        'admin'
    )
    ON CONFLICT (id) DO UPDATE SET
        email = EXCLUDED.email,
        phone = EXCLUDED.phone,
        full_name = EXCLUDED.full_name,
        role = 'admin',
        updated_at = now();
END $$;
