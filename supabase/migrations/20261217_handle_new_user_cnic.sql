-- ============================================================================
-- Migration: 20261217_handle_new_user_cnic.sql
-- Description: Ensure handle_new_user() populates worker CNIC, cnic_doc_url,
--              skills, experience_years, hourly_rate, locality, bio, and
--              PendingVerification status even when email confirmation yields
--              a null client session during signUp().
-- ============================================================================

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
        COALESCE(NEW.raw_user_meta_data->>'full_name', 'HomeEase User'),
        COALESCE(NEW.raw_user_meta_data->>'role', 'household')
    )
    ON CONFLICT (id) DO UPDATE SET
        email = EXCLUDED.email,
        phone = COALESCE(EXCLUDED.phone, public.profiles.phone),
        full_name = COALESCE(EXCLUDED.full_name, public.profiles.full_name),
        role = COALESCE(EXCLUDED.role, public.profiles.role),
        updated_at = now();

    IF (NEW.raw_user_meta_data->>'role' = 'worker') THEN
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
            cnic_doc_url
        )
        VALUES (
            NEW.id,
            v_skills,
            COALESCE(NULLIF(regexp_replace(COALESCE(NEW.raw_user_meta_data->>'experience_years', ''), '[^0-9]', '', 'g'), '')::int, 1),
            COALESCE(NULLIF(regexp_replace(COALESCE(NEW.raw_user_meta_data->>'hourly_rate', ''), '[^0-9.]', '', 'g'), '')::numeric, 500),
            COALESCE(NULLIF(NEW.raw_user_meta_data->>'locality', ''), 'Mandian'),
            NULLIF(NEW.raw_user_meta_data->>'latitude', '')::double precision,
            NULLIF(NEW.raw_user_meta_data->>'longitude', '')::double precision,
            COALESCE(NULLIF(NEW.raw_user_meta_data->>'bio', ''), 'Domestic service professional'),
            false,
            'PendingVerification',
            NULLIF(NEW.raw_user_meta_data->>'cnic', ''),
            NULLIF(NEW.raw_user_meta_data->>'cnic_doc_url', '')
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
            updated_at = now();
    END IF;

    RETURN NEW;
END;
$function$;

ALTER TABLE public.worker_profiles
    ALTER COLUMN verified SET DEFAULT false,
    ALTER COLUMN verification_status SET DEFAULT 'PendingVerification';
