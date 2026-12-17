-- ============================================================================
-- Migration: 20261217_full_cloud_upgrade.sql
-- Description: Full end-to-end cloud upgrade:
--   1. Harden handle_new_user() with COALESCE on latitude/longitude + full metadata
--   2. Add rejection_reason & real worker payout columns on worker_profiles
--   3. Add bookings.category and reviews.performance_rating
--   4. Fix jobs_status_check to accept 'assigned'
--   5. Fix audit_logs & notifications RLS policies
--   6. Create public.chat_messages table with RLS & Realtime
--   7. Create SECURITY DEFINER RPC check_worker_slot_conflict
-- ============================================================================

-- 1. Worker profile governance & real payout columns
ALTER TABLE public.worker_profiles
    ADD COLUMN IF NOT EXISTS rejection_reason TEXT,
    ADD COLUMN IF NOT EXISTS payout_provider TEXT,
    ADD COLUMN IF NOT EXISTS payout_account_title TEXT,
    ADD COLUMN IF NOT EXISTS payout_account_number TEXT,
    ALTER COLUMN verified SET DEFAULT false,
    ALTER COLUMN verification_status SET DEFAULT 'PendingVerification';

-- 2. Bookings & Reviews missing columns
ALTER TABLE public.bookings
    ADD COLUMN IF NOT EXISTS category TEXT DEFAULT 'Domestic Service';

ALTER TABLE public.reviews
    ADD COLUMN IF NOT EXISTS performance_rating INTEGER CHECK (performance_rating BETWEEN 1 AND 5);

-- 3. Fix jobs_status_check to support 'assigned' used by JobRepository.acceptApplication
ALTER TABLE public.jobs DROP CONSTRAINT IF EXISTS jobs_status_check;
ALTER TABLE public.jobs
    ADD CONSTRAINT jobs_status_check CHECK (status IN ('open', 'assigned', 'in_progress', 'completed', 'cancelled'));

-- 4. Update handle_new_user() with safe latitude/longitude defaults so NOT NULL never aborts signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $function$
DECLARE
    v_skills text[];
BEGIN
    INSERT INTO public.profiles (id, email, phone, full_name, role)
    VALUES (
        NEW.id,
        NEW.email,
        NEW.raw_user_meta_data->>'phone',
        COALESCE(NULLIF(NEW.raw_user_meta_data->>'full_name', ''), 'HomeEase User'),
        COALESCE(NULLIF(lower(NEW.raw_user_meta_data->>'role'), ''), 'household')
    )
    ON CONFLICT (id) DO UPDATE SET
        email = EXCLUDED.email,
        phone = COALESCE(EXCLUDED.phone, public.profiles.phone),
        full_name = COALESCE(EXCLUDED.full_name, public.profiles.full_name),
        role = COALESCE(EXCLUDED.role, public.profiles.role),
        updated_at = now();

    IF (lower(COALESCE(NEW.raw_user_meta_data->>'role', '')) = 'worker') THEN
        IF (NEW.raw_user_meta_data ? 'skills' AND jsonb_typeof(NEW.raw_user_meta_data->'skills') = 'array') THEN
            SELECT COALESCE(array_agg(elem), ARRAY['Cleaner']::text[])
            INTO v_skills
            FROM jsonb_array_elements_text(NEW.raw_user_meta_data->'skills') AS elem;
        ELSIF (NEW.raw_user_meta_data->>'category' IS NOT NULL AND NEW.raw_user_meta_data->>'category' <> '') THEN
            v_skills := ARRAY[NEW.raw_user_meta_data->>'category'];
        ELSE
            v_skills := ARRAY['Cleaner']::text[];
        END IF;

        INSERT INTO public.worker_profiles (
            id,
            skills,
            experience_years,
            hourly_rate,
            locality,
            latitude,
            longitude,
            bio,
            verified,
            verification_status,
            cnic,
            cnic_doc_url,
            payout_provider,
            payout_account_title,
            payout_account_number
        )
        VALUES (
            NEW.id,
            v_skills,
            COALESCE(NULLIF(regexp_replace(COALESCE(NEW.raw_user_meta_data->>'experience_years', ''), '[^0-9]', '', 'g'), '')::int, 1),
            COALESCE(NULLIF(regexp_replace(COALESCE(NEW.raw_user_meta_data->>'hourly_rate', ''), '[^0-9.]', '', 'g'), '')::numeric, 500),
            COALESCE(NULLIF(NEW.raw_user_meta_data->>'locality', ''), 'Abbottabad'),
            COALESCE(NULLIF(NEW.raw_user_meta_data->>'latitude', '')::double precision, 34.1983),
            COALESCE(NULLIF(NEW.raw_user_meta_data->>'longitude', '')::double precision, 73.2425),
            COALESCE(NULLIF(NEW.raw_user_meta_data->>'bio', ''), 'Domestic service professional'),
            false,
            'PendingVerification',
            NULLIF(NEW.raw_user_meta_data->>'cnic', ''),
            NULLIF(NEW.raw_user_meta_data->>'cnic_doc_url', ''),
            NULLIF(NEW.raw_user_meta_data->>'payout_provider', ''),
            NULLIF(NEW.raw_user_meta_data->>'payout_account_title', ''),
            NULLIF(NEW.raw_user_meta_data->>'payout_account_number', '')
        )
        ON CONFLICT (id) DO UPDATE SET
            skills = COALESCE(EXCLUDED.skills, public.worker_profiles.skills),
            experience_years = COALESCE(EXCLUDED.experience_years, public.worker_profiles.experience_years),
            hourly_rate = COALESCE(EXCLUDED.hourly_rate, public.worker_profiles.hourly_rate),
            locality = COALESCE(EXCLUDED.locality, public.worker_profiles.locality),
            latitude = COALESCE(EXCLUDED.latitude, public.worker_profiles.latitude),
            longitude = COALESCE(EXCLUDED.longitude, public.worker_profiles.longitude),
            bio = COALESCE(EXCLUDED.bio, public.worker_profiles.bio),
            cnic = COALESCE(EXCLUDED.cnic, public.worker_profiles.cnic),
            cnic_doc_url = COALESCE(EXCLUDED.cnic_doc_url, public.worker_profiles.cnic_doc_url),
            payout_provider = COALESCE(EXCLUDED.payout_provider, public.worker_profiles.payout_provider),
            payout_account_title = COALESCE(EXCLUDED.payout_account_title, public.worker_profiles.payout_account_title),
            payout_account_number = COALESCE(EXCLUDED.payout_account_number, public.worker_profiles.payout_account_number),
            updated_at = now();
    END IF;

    RETURN NEW;
END;
$function$;

-- 5. Fix audit_logs & notifications RLS policies
DROP POLICY IF EXISTS "Admins can read audit_logs" ON public.audit_logs;
DROP POLICY IF EXISTS "Authenticated users can insert audit_logs" ON public.audit_logs;
DROP POLICY IF EXISTS "Admin can read audit logs" ON public.audit_logs;
DROP POLICY IF EXISTS "Authenticated can insert audit logs" ON public.audit_logs;

CREATE POLICY "Authenticated can insert audit logs"
    ON public.audit_logs FOR INSERT TO authenticated
    WITH CHECK (true);

CREATE POLICY "Admin can read audit logs"
    ON public.audit_logs FOR SELECT TO authenticated
    USING (
        EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND lower(p.role) = 'admin')
    );

DROP POLICY IF EXISTS "Users can delete own notifications" ON public.notifications;
CREATE POLICY "Users can delete own notifications"
    ON public.notifications FOR DELETE TO authenticated
    USING (auth.uid()::text = user_id);

-- 6. Admin visibility on jobs and job_applications
DROP POLICY IF EXISTS "Admin can view all jobs" ON public.jobs;
CREATE POLICY "Admin can view all jobs"
    ON public.jobs FOR SELECT TO authenticated
    USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND lower(p.role) = 'admin'));

DROP POLICY IF EXISTS "Admin can view all job_applications" ON public.job_applications;
CREATE POLICY "Admin can view all job_applications"
    ON public.job_applications FOR SELECT TO authenticated
    USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND lower(p.role) = 'admin'));

-- 7. Cloud-persisted Chat Messages table
CREATE TABLE IF NOT EXISTS public.chat_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    conversation_id TEXT NOT NULL,
    booking_id UUID REFERENCES public.bookings(id) ON DELETE SET NULL,
    sender_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    sender_name TEXT NOT NULL,
    sender_role TEXT NOT NULL,
    recipient_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
    message TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_chat_messages_conv ON public.chat_messages(conversation_id, created_at);
ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Chat participants can view messages" ON public.chat_messages;
CREATE POLICY "Chat participants can view messages"
    ON public.chat_messages FOR SELECT TO authenticated
    USING (
        auth.uid() = sender_id
        OR auth.uid() = recipient_id
        OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND lower(p.role) = 'admin')
    );

DROP POLICY IF EXISTS "Authenticated users can send messages" ON public.chat_messages;
CREATE POLICY "Authenticated users can send messages"
    ON public.chat_messages FOR INSERT TO authenticated
    WITH CHECK (auth.uid() = sender_id);

-- 8. Multi-tenant Booking Conflict Check RPC (SECURITY DEFINER bypasses other-household bookings RLS safely)
CREATE OR REPLACE FUNCTION public.check_worker_slot_conflict(
    p_worker_id UUID,
    p_service_date DATE,
    p_start_time TEXT,
    p_duration_hours INTEGER
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $function$
DECLARE
    v_req_start_min INTEGER;
    v_req_end_min INTEGER;
    v_rec RECORD;
    v_ex_start_min INTEGER;
    v_ex_end_min INTEGER;
BEGIN
    v_req_start_min := split_part(p_start_time, ':', 1)::int * 60 + COALESCE(NULLIF(regexp_replace(split_part(p_start_time, ':', 2), '[^0-9]', '', 'g'), '')::int, 0);
    IF lower(p_start_time) LIKE '%pm%' AND split_part(p_start_time, ':', 1)::int < 12 THEN
        v_req_start_min := v_req_start_min + 720;
    ELSIF lower(p_start_time) LIKE '%am%' AND split_part(p_start_time, ':', 1)::int = 12 THEN
        v_req_start_min := v_req_start_min - 720;
    END IF;
    v_req_end_min := v_req_start_min + GREATEST(p_duration_hours, 1) * 60;

    FOR v_rec IN
        SELECT start_time, duration_hours
        FROM public.bookings
        WHERE worker_id = p_worker_id
          AND service_date = p_service_date
          AND status IN ('Pending', 'Accepted', 'In Progress', 'pending', 'accepted', 'in_progress')
    LOOP
        v_ex_start_min := split_part(v_rec.start_time, ':', 1)::int * 60 + COALESCE(NULLIF(regexp_replace(split_part(v_rec.start_time, ':', 2), '[^0-9]', '', 'g'), '')::int, 0);
        IF lower(v_rec.start_time) LIKE '%pm%' AND split_part(v_rec.start_time, ':', 1)::int < 12 THEN
            v_ex_start_min := v_ex_start_min + 720;
        ELSIF lower(v_rec.start_time) LIKE '%am%' AND split_part(v_rec.start_time, ':', 1)::int = 12 THEN
            v_ex_start_min := v_ex_start_min - 720;
        END IF;
        v_ex_end_min := v_ex_start_min + GREATEST(v_rec.duration_hours, 1) * 60;

        IF v_req_start_min < v_ex_end_min AND v_ex_start_min < v_req_end_min THEN
            RETURN TRUE;
        END IF;
    END LOOP;

    RETURN FALSE;
END;
$function$;

-- 9. Instant Sign-Up confirmation trigger on auth.users (User decision A2: do not block login on email link)
CREATE OR REPLACE FUNCTION public.auto_confirm_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $function$
BEGIN
    NEW.email_confirmed_at := COALESCE(NEW.email_confirmed_at, now());
    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_auto_confirm_new_user ON auth.users;
CREATE TRIGGER trg_auto_confirm_new_user
    BEFORE INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.auto_confirm_new_user();

UPDATE auth.users
SET email_confirmed_at = COALESCE(email_confirmed_at, now())
WHERE email_confirmed_at IS NULL;
