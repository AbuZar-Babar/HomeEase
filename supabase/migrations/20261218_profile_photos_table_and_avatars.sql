-- ============================================================================
-- Migration: 20261218_profile_photos_table_and_avatars.sql
-- Description: Create dedicated `public.profile_photos` table, `profile-photos`
--              Supabase Storage bucket + RLS policies, sync triggers to keep
--              `public.profiles.avatar_url` in sync, signup metadata support,
--              and assign distinct profile photos (PFPs) to all existing
--              accounts in the project.
-- ============================================================================

-- 1. Create `public.profile_photos` table
CREATE TABLE IF NOT EXISTS public.profile_photos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    photo_url TEXT NOT NULL,
    storage_path TEXT,
    is_active BOOLEAN NOT NULL DEFAULT true,
    uploaded_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_profile_photos_user_id
    ON public.profile_photos(user_id);

CREATE UNIQUE INDEX IF NOT EXISTS idx_profile_photos_active_user
    ON public.profile_photos(user_id)
    WHERE (is_active = true);

-- 2. Trigger functions to enforce 1 active photo per user & sync `profiles.avatar_url`
CREATE OR REPLACE FUNCTION public.deactivate_previous_profile_photos()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $function$
BEGIN
    IF pg_trigger_depth() > 1 THEN
        RETURN NEW;
    END IF;

    IF NEW.is_active = true THEN
        UPDATE public.profile_photos
        SET is_active = false
        WHERE user_id = NEW.user_id
          AND id IS DISTINCT FROM NEW.id
          AND is_active = true;
    END IF;

    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_deactivate_previous_profile_photos ON public.profile_photos;
CREATE TRIGGER trg_deactivate_previous_profile_photos
    BEFORE INSERT OR UPDATE ON public.profile_photos
    FOR EACH ROW EXECUTE FUNCTION public.deactivate_previous_profile_photos();

CREATE OR REPLACE FUNCTION public.sync_profile_avatar_url()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $function$
DECLARE
    v_user_id UUID;
    v_active_url TEXT;
BEGIN
    v_user_id := COALESCE(NEW.user_id, OLD.user_id);

    SELECT photo_url
    INTO v_active_url
    FROM public.profile_photos
    WHERE user_id = v_user_id
      AND is_active = true
    ORDER BY uploaded_at DESC
    LIMIT 1;

    UPDATE public.profiles
    SET avatar_url = v_active_url,
        updated_at = now()
    WHERE id = v_user_id;

    RETURN COALESCE(NEW, OLD);
END;
$function$;

DROP TRIGGER IF EXISTS trg_sync_profile_avatar_url ON public.profile_photos;
CREATE TRIGGER trg_sync_profile_avatar_url
    AFTER INSERT OR UPDATE OR DELETE ON public.profile_photos
    FOR EACH ROW EXECUTE FUNCTION public.sync_profile_avatar_url();

-- 3. Enable RLS on `public.profile_photos`
ALTER TABLE public.profile_photos ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Profile photos are publicly readable" ON public.profile_photos;
CREATE POLICY "Profile photos are publicly readable"
    ON public.profile_photos FOR SELECT
    TO authenticated, anon
    USING (true);

DROP POLICY IF EXISTS "Users can insert their own profile photos" ON public.profile_photos;
CREATE POLICY "Users can insert their own profile photos"
    ON public.profile_photos FOR INSERT
    TO authenticated
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users can update their own profile photos" ON public.profile_photos;
CREATE POLICY "Users can update their own profile photos"
    ON public.profile_photos FOR UPDATE
    TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users can delete their own profile photos" ON public.profile_photos;
CREATE POLICY "Users can delete their own profile photos"
    ON public.profile_photos FOR DELETE
    TO authenticated
    USING ((SELECT auth.uid()) = user_id);

-- 4. Create public Storage bucket 'profile-photos' & RLS policies
INSERT INTO storage.buckets (id, name, public)
VALUES ('profile-photos', 'profile-photos', true)
ON CONFLICT (id) DO UPDATE SET public = true;

DROP POLICY IF EXISTS "Public read access for profile-photos" ON storage.objects;
CREATE POLICY "Public read access for profile-photos"
    ON storage.objects FOR SELECT
    TO public
    USING (bucket_id = 'profile-photos');

DROP POLICY IF EXISTS "Authenticated upload access for profile-photos" ON storage.objects;
CREATE POLICY "Authenticated upload access for profile-photos"
    ON storage.objects FOR INSERT
    TO authenticated
    WITH CHECK (bucket_id = 'profile-photos');

DROP POLICY IF EXISTS "Authenticated update access for profile-photos" ON storage.objects;
CREATE POLICY "Authenticated update access for profile-photos"
    ON storage.objects FOR UPDATE
    TO authenticated
    USING (bucket_id = 'profile-photos')
    WITH CHECK (bucket_id = 'profile-photos');

DROP POLICY IF EXISTS "Authenticated delete access for profile-photos" ON storage.objects;
CREATE POLICY "Authenticated delete access for profile-photos"
    ON storage.objects FOR DELETE
    TO authenticated
    USING (bucket_id = 'profile-photos');

-- 5. Update `handle_new_user()` so signup metadata `avatar_url` persists cleanly
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $function$
DECLARE
    v_skills text[];
    v_avatar text;
BEGIN
    v_avatar := NULLIF(NEW.raw_user_meta_data->>'avatar_url', '');

    INSERT INTO public.profiles (id, email, phone, full_name, role, avatar_url)
    VALUES (
        NEW.id,
        NEW.email,
        NEW.raw_user_meta_data->>'phone',
        COALESCE(NEW.raw_user_meta_data->>'full_name', 'HomeEase User'),
        COALESCE(NEW.raw_user_meta_data->>'role', 'household'),
        v_avatar
    )
    ON CONFLICT (id) DO UPDATE SET
        email = EXCLUDED.email,
        phone = COALESCE(EXCLUDED.phone, public.profiles.phone),
        full_name = COALESCE(EXCLUDED.full_name, public.profiles.full_name),
        role = COALESCE(EXCLUDED.role, public.profiles.role),
        avatar_url = COALESCE(EXCLUDED.avatar_url, public.profiles.avatar_url),
        updated_at = now();

    IF v_avatar IS NOT NULL THEN
        INSERT INTO public.profile_photos (user_id, photo_url, storage_path, is_active)
        VALUES (NEW.id, v_avatar, 'signup-metadata', true);
    END IF;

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

-- 6. Seed profile photos for ALL existing accounts in `public.profiles`
WITH desired_avatars(user_id, photo_url, storage_path) AS (
    VALUES
        -- Admin
        ('00000000-0000-0000-0000-000000000099'::uuid, 'https://randomuser.me/api/portraits/men/1.jpg', 'seeded/admin_1.jpg'),
        -- Households
        ('00000000-0000-0000-0000-000000000001'::uuid, 'https://randomuser.me/api/portraits/men/11.jpg', 'seeded/household_01.jpg'),
        ('00000000-0000-0000-0000-000000000002'::uuid, 'https://randomuser.me/api/portraits/men/12.jpg', 'seeded/household_02.jpg'),
        ('00000000-0000-0000-0000-000000000003'::uuid, 'https://randomuser.me/api/portraits/men/13.jpg', 'seeded/household_03.jpg'),
        ('00000000-0000-0000-0000-000000000004'::uuid, 'https://randomuser.me/api/portraits/women/11.jpg', 'seeded/household_04.jpg'),
        ('00000000-0000-0000-0000-000000000005'::uuid, 'https://randomuser.me/api/portraits/men/14.jpg', 'seeded/household_05.jpg'),
        ('00000000-0000-0000-0000-000000000006'::uuid, 'https://randomuser.me/api/portraits/women/12.jpg', 'seeded/household_06.jpg'),
        ('49118c44-2a06-4b83-a2ae-0b9ea949f81d'::uuid, 'https://randomuser.me/api/portraits/men/15.jpg', 'seeded/ali_household.jpg'),
        ('f4cd54c1-de0a-485e-bf3e-efaf14832271'::uuid, 'https://randomuser.me/api/portraits/men/16.jpg', 'seeded/amanullah_household.jpg'),
        ('169a4c8e-7efe-4bca-b49c-c7d667aa24d9'::uuid, 'https://randomuser.me/api/portraits/men/17.jpg', 'seeded/amanullah_khan_household.jpg'),
        ('06f17911-ae22-4cdb-8096-3f9750bc518d'::uuid, 'https://randomuser.me/api/portraits/women/13.jpg', 'seeded/fatima_household.jpg'),
        ('0aca0fed-6d60-4978-8ea1-5e6c4857ffac'::uuid, 'https://randomuser.me/api/portraits/men/18.jpg', 'seeded/hashir_household.jpg'),
        ('9dd1f01a-58ef-4a42-b00d-239b4996a666'::uuid, 'https://randomuser.me/api/portraits/men/19.jpg', 'seeded/umar_household.jpg'),
        -- Workers
        ('00000000-0000-0000-0000-000000000010'::uuid, 'https://randomuser.me/api/portraits/women/21.jpg', 'seeded/worker_10.jpg'),
        ('00000000-0000-0000-0000-000000000011'::uuid, 'https://randomuser.me/api/portraits/women/22.jpg', 'seeded/worker_11.jpg'),
        ('00000000-0000-0000-0000-000000000012'::uuid, 'https://randomuser.me/api/portraits/women/23.jpg', 'seeded/worker_12.jpg'),
        ('00000000-0000-0000-0000-000000000013'::uuid, 'https://randomuser.me/api/portraits/women/24.jpg', 'seeded/worker_13.jpg'),
        ('00000000-0000-0000-0000-000000000014'::uuid, 'https://randomuser.me/api/portraits/women/25.jpg', 'seeded/worker_14.jpg'),
        ('00000000-0000-0000-0000-000000000015'::uuid, 'https://randomuser.me/api/portraits/women/26.jpg', 'seeded/worker_15.jpg'),
        ('00000000-0000-0000-0000-000000000016'::uuid, 'https://randomuser.me/api/portraits/men/21.jpg', 'seeded/worker_16.jpg'),
        ('00000000-0000-0000-0000-000000000017'::uuid, 'https://randomuser.me/api/portraits/men/22.jpg', 'seeded/worker_17.jpg'),
        ('00000000-0000-0000-0000-000000000018'::uuid, 'https://randomuser.me/api/portraits/men/23.jpg', 'seeded/worker_18.jpg'),
        ('00000000-0000-0000-0000-000000000019'::uuid, 'https://randomuser.me/api/portraits/men/24.jpg', 'seeded/worker_19.jpg'),
        ('00000000-0000-0000-0000-000000000020'::uuid, 'https://randomuser.me/api/portraits/men/25.jpg', 'seeded/worker_20.jpg'),
        ('00000000-0000-0000-0000-000000000021'::uuid, 'https://randomuser.me/api/portraits/men/26.jpg', 'seeded/worker_21.jpg'),
        ('00000000-0000-0000-0000-000000000022'::uuid, 'https://randomuser.me/api/portraits/men/27.jpg', 'seeded/worker_22.jpg'),
        ('00000000-0000-0000-0000-000000000023'::uuid, 'https://randomuser.me/api/portraits/women/27.jpg', 'seeded/worker_23.jpg'),
        ('00000000-0000-0000-0000-000000000024'::uuid, 'https://randomuser.me/api/portraits/men/28.jpg', 'seeded/worker_24.jpg'),
        ('716bf816-3b60-4567-8282-10b7f91162db'::uuid, 'https://randomuser.me/api/portraits/men/29.jpg', 'seeded/abuzar_worker.jpg'),
        ('8ae11776-ce96-454c-aa4b-7f0f6402fd45'::uuid, 'https://randomuser.me/api/portraits/women/28.jpg', 'seeded/amna_worker.jpg'),
        ('aa4b70c0-53bd-4da5-93d8-56922730b237'::uuid, 'https://randomuser.me/api/portraits/men/30.jpg', 'seeded/example_worker.jpg'),
        ('11b8f542-2d72-4668-b067-92d3580cefc7'::uuid, 'https://randomuser.me/api/portraits/men/31.jpg', 'seeded/hashir_worker.jpg'),
        ('cf551f9a-33ff-4596-a4c3-3f08a4a960e4'::uuid, 'https://randomuser.me/api/portraits/women/29.jpg', 'seeded/name_worker.jpg'),
        ('ab78fb3d-2024-4759-b32e-29fbd73519ea'::uuid, 'https://randomuser.me/api/portraits/men/32.jpg', 'seeded/umar_worker.jpg')
)
INSERT INTO public.profile_photos (user_id, photo_url, storage_path, is_active)
SELECT d.user_id, d.photo_url, d.storage_path, true
FROM desired_avatars d
INNER JOIN public.profiles p ON p.id = d.user_id
WHERE NOT EXISTS (
    SELECT 1
    FROM public.profile_photos pp
    WHERE pp.user_id = d.user_id
      AND pp.is_active = true
);

-- Fallback for any other existing profile created concurrently without a photo
INSERT INTO public.profile_photos (user_id, photo_url, storage_path, is_active)
SELECT
    p.id,
    'https://ui-avatars.com/api/?name=' || replace(coalesce(nullif(trim(p.full_name), ''), 'HomeEase'), ' ', '+') || '&background=0F594E&color=ffffff&size=256&format=png',
    'seeded/generated_avatar.png',
    true
FROM public.profiles p
WHERE (p.avatar_url IS NULL OR trim(p.avatar_url) = '')
  AND NOT EXISTS (
      SELECT 1
      FROM public.profile_photos pp
      WHERE pp.user_id = p.id
        AND pp.is_active = true
  );
