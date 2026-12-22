-- Apply only after deploying a compatible client to a staging project.
BEGIN;

CREATE SCHEMA IF NOT EXISTS homeease_private;
REVOKE ALL ON SCHEMA homeease_private FROM PUBLIC;
GRANT USAGE ON SCHEMA homeease_private TO authenticated;

CREATE FUNCTION homeease_private.is_admin()
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.profiles
        WHERE id = auth.uid() AND role = 'admin'
    )
$$;

CREATE FUNCTION homeease_private.object_name(reference text, bucket text)
RETURNS text
LANGUAGE sql IMMUTABLE STRICT SET search_path = ''
AS $$
    SELECT CASE
        WHEN reference LIKE 'https://%' THEN
            substring(reference FROM '^https://[^/]+/storage/v1/object/public/' || bucket || '/([^?#]+)$')
        WHEN starts_with(reference, bucket || '/') THEN substr(reference, length(bucket) + 2)
        WHEN split_part(reference, '/', 1) IN ('verification-docs', 'receipts', 'disputes', 'chat-attachments') THEN NULL
        ELSE reference
    END
$$;

CREATE FUNCTION homeease_private.can_read_attachment(bucket text, object_name text)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
    SELECT auth.uid() IS NOT NULL AND (
        split_part(object_name, '/', 1) = auth.uid()::text
        OR CASE bucket
            WHEN 'verification-docs' THEN
                homeease_private.is_admin() OR EXISTS (
                    SELECT 1 FROM public.worker_profiles w
                    WHERE w.id = auth.uid()
                      AND homeease_private.object_name(w.cnic_doc_url, bucket) = object_name
                )
            WHEN 'receipts' THEN EXISTS (
                SELECT 1 FROM public.bookings b
                WHERE homeease_private.object_name(b.receipt_url, bucket) = object_name
                  AND (auth.uid() IN (b.employer_id, b.worker_id) OR homeease_private.is_admin())
            )
            WHEN 'disputes' THEN EXISTS (
                SELECT 1 FROM public.disputes d
                WHERE homeease_private.object_name(d.evidence_path, bucket) = object_name
                  AND (auth.uid() IN (d.complainant_id, d.respondent_id) OR homeease_private.is_admin())
            )
            WHEN 'chat-attachments' THEN EXISTS (
                SELECT 1 FROM public.chat_messages c
                WHERE homeease_private.object_name(c.attachment_url, bucket) = object_name
                  AND (auth.uid() IN (c.sender_id, c.recipient_id) OR homeease_private.is_admin())
            )
            ELSE false
        END
    )
$$;

REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA homeease_private FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION homeease_private.can_read_attachment(text, text) TO authenticated;

UPDATE storage.buckets SET public = false
WHERE id IN ('verification-docs', 'receipts', 'disputes', 'chat-attachments');

DROP POLICY IF EXISTS "Public read access for verification-docs" ON storage.objects;
DROP POLICY IF EXISTS "Public upload access for verification-docs" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated update access for verification-docs" ON storage.objects;
DROP POLICY IF EXISTS "Public read access for receipts and disputes" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated upload access for receipts and disputes" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated update access for receipts and disputes" ON storage.objects;
DROP POLICY IF EXISTS "Public read access for chat-attachments" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated upload access for chat-attachments" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated update access for chat-attachments" ON storage.objects;

CREATE POLICY "HomeEase read authorized private attachments"
ON storage.objects FOR SELECT TO authenticated
USING (
    bucket_id IN ('verification-docs', 'receipts', 'disputes', 'chat-attachments')
    AND homeease_private.can_read_attachment(bucket_id, name)
);

CREATE POLICY "HomeEase insert own private attachments"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (
    bucket_id IN ('verification-docs', 'receipts', 'disputes', 'chat-attachments')
    AND split_part(name, '/', 1) = (SELECT auth.uid())::text
    AND split_part(name, '/', 2) <> ''
    AND name !~ '(^|/)\.{1,2}(/|$)'
);

-- Legacy references remain readable through the row they were attached to.
-- New or replaced references must be an existing object in the caller's folder.
CREATE FUNCTION homeease_private.check_attachment()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
    field_name text := TG_ARGV[0];
    bucket text := TG_ARGV[1];
    reference text := to_jsonb(NEW)->>field_name;
    path text;
    receipt_path text;
    actor uuid := auth.uid();
BEGIN
    IF actor IS NULL THEN
        RETURN NEW;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF (to_jsonb(NEW) -> TG_ARGV[2]) IS DISTINCT FROM (to_jsonb(OLD) -> TG_ARGV[2])
           OR (to_jsonb(NEW) -> TG_ARGV[3]) IS DISTINCT FROM (to_jsonb(OLD) -> TG_ARGV[3]) THEN
            RAISE EXCEPTION 'Attachment participant cannot be reassigned' USING ERRCODE = '42501';
        END IF;
        IF reference IS NOT DISTINCT FROM to_jsonb(OLD)->>field_name THEN
            RETURN NEW;
        END IF;
    END IF;

    IF nullif(btrim(reference), '') IS NULL THEN
        RETURN jsonb_populate_record(NEW, jsonb_build_object(field_name, NULL::text));
    END IF;
    IF (to_jsonb(NEW)->>TG_ARGV[2]) IS DISTINCT FROM actor::text THEN
        RAISE EXCEPTION 'Only the originating participant may attach a file' USING ERRCODE = '42501';
    END IF;
    -- A payment dispute may point to the disputed booking's existing receipt.
    IF bucket = 'disputes' THEN
        receipt_path := homeease_private.object_name(reference, 'receipts');
        IF EXISTS (
            SELECT 1 FROM public.bookings b
            WHERE b.id = (to_jsonb(NEW)->>'booking_id')::uuid
              AND actor IN (b.employer_id, b.worker_id)
              AND homeease_private.object_name(b.receipt_url, 'receipts') = receipt_path
        ) THEN
            RETURN jsonb_populate_record(NEW, jsonb_build_object(field_name, 'receipts/' || receipt_path));
        END IF;
    END IF;
    path := homeease_private.object_name(reference, bucket);
    IF NOT EXISTS (
        SELECT 1 FROM storage.objects o
        WHERE o.bucket_id = bucket AND o.name = path
          AND split_part(o.name, '/', 1) = actor::text
    ) THEN
        RAISE EXCEPTION 'Invalid attachment reference' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END
$$;
REVOKE EXECUTE ON FUNCTION homeease_private.check_attachment() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER validate_verification_attachment BEFORE INSERT OR UPDATE ON public.worker_profiles
FOR EACH ROW EXECUTE FUNCTION homeease_private.check_attachment('cnic_doc_url', 'verification-docs', 'id', 'id');
CREATE TRIGGER validate_receipt_attachment BEFORE INSERT OR UPDATE ON public.bookings
FOR EACH ROW EXECUTE FUNCTION homeease_private.check_attachment('receipt_url', 'receipts', 'employer_id', 'worker_id');
CREATE TRIGGER validate_dispute_attachment BEFORE INSERT OR UPDATE ON public.disputes
FOR EACH ROW EXECUTE FUNCTION homeease_private.check_attachment('evidence_path', 'disputes', 'complainant_id', 'respondent_id');
CREATE TRIGGER validate_chat_attachment BEFORE INSERT OR UPDATE ON public.chat_messages
FOR EACH ROW EXECUTE FUNCTION homeease_private.check_attachment('attachment_url', 'chat-attachments', 'sender_id', 'recipient_id');

-- Do not allow client-supplied role changes or client-created privileged profiles.
CREATE FUNCTION homeease_private.protect_profile_identity()
RETURNS trigger
LANGUAGE plpgsql SET search_path = ''
AS $$
BEGIN
    IF current_user IN ('anon', 'authenticated') THEN
        IF TG_OP = 'INSERT' THEN
            RAISE EXCEPTION 'Sign-up creates the profile' USING ERRCODE = '42501';
        ELSIF NEW.role IS DISTINCT FROM OLD.role OR NEW.id IS DISTINCT FROM OLD.id THEN
            RAISE EXCEPTION 'Profile identity cannot be changed' USING ERRCODE = '42501';
        END IF;
    END IF;
    RETURN NEW;
END
$$;

-- Admin approval is allowed through existing admin UPDATE RLS.
CREATE FUNCTION homeease_private.protect_worker_verification()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
    IF auth.uid() IS NULL OR homeease_private.is_admin() THEN
        RETURN NEW;
    END IF;
    IF TG_OP = 'INSERT' THEN
        IF NEW.verified OR NEW.verification_status IS DISTINCT FROM 'PendingVerification'
            OR NEW.rejection_reason IS NOT NULL THEN
            RAISE EXCEPTION 'Worker verification must be managed by an administrator' USING ERRCODE = '42501';
        END IF;
    ELSIF NEW.verified IS DISTINCT FROM OLD.verified
        OR NEW.verification_status IS DISTINCT FROM OLD.verification_status
        OR NEW.rejection_reason IS DISTINCT FROM OLD.rejection_reason
        OR (OLD.verified AND (NEW.cnic IS DISTINCT FROM OLD.cnic OR NEW.cnic_doc_url IS DISTINCT FROM OLD.cnic_doc_url)) THEN
        RAISE EXCEPTION 'Worker verification must be managed by an administrator' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END
$$;

REVOKE EXECUTE ON FUNCTION homeease_private.protect_profile_identity(),
    homeease_private.protect_worker_verification() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER protect_profile_identity BEFORE INSERT OR UPDATE ON public.profiles
FOR EACH ROW EXECUTE FUNCTION homeease_private.protect_profile_identity();
CREATE TRIGGER protect_worker_verification BEFORE INSERT OR UPDATE ON public.worker_profiles
FOR EACH ROW EXECUTE FUNCTION homeease_private.protect_worker_verification();

-- Row-level policies cannot hide CNIC columns on otherwise visible marketplace rows.
REVOKE SELECT ON public.worker_profiles FROM PUBLIC, anon, authenticated;
REVOKE SELECT (cnic, cnic_doc_url) ON public.worker_profiles FROM PUBLIC, anon, authenticated;
REVOKE SELECT ON public.profiles FROM PUBLIC, anon;
GRANT SELECT (
    id, skills, experience_years, hourly_rate, locality, bio, rating, reviews_count,
    verified, availability, latitude, longitude, profile_visibility, created_at,
    updated_at, verification_status, rejection_reason, payout_provider,
    payout_account_title, payout_account_number
) ON public.worker_profiles TO authenticated;

CREATE FUNCTION public.get_worker_verification_details(p_worker_id uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
    SELECT jsonb_build_object('cnic', w.cnic, 'cnic_doc_url', w.cnic_doc_url)
    FROM public.worker_profiles w
    WHERE w.id = p_worker_id AND (auth.uid() = p_worker_id OR homeease_private.is_admin())
$$;
REVOKE EXECUTE ON FUNCTION public.get_worker_verification_details(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_worker_verification_details(uuid) TO authenticated;

-- New registrations may self-select a marketplace role only.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
    v_skills text[];
    v_avatar text;
    v_role text;
BEGIN
    v_role := CASE WHEN NEW.raw_user_meta_data->>'role' = 'worker' THEN 'worker' ELSE 'household' END;
    v_avatar := NULLIF(NEW.raw_user_meta_data->>'avatar_url', '');

    INSERT INTO public.profiles (id, email, phone, full_name, role, avatar_url)
    VALUES (
        NEW.id,
        NEW.email,
        NEW.raw_user_meta_data->>'phone',
        COALESCE(NEW.raw_user_meta_data->>'full_name', 'HomeEase User'),
        v_role,
        v_avatar
    )
    ON CONFLICT (id) DO UPDATE SET
        email = EXCLUDED.email,
        phone = COALESCE(EXCLUDED.phone, public.profiles.phone),
        full_name = COALESCE(EXCLUDED.full_name, public.profiles.full_name),
        avatar_url = COALESCE(EXCLUDED.avatar_url, public.profiles.avatar_url),
        updated_at = now();

    IF v_avatar IS NOT NULL THEN
        INSERT INTO public.profile_photos (user_id, photo_url, storage_path, is_active)
        VALUES (NEW.id, v_avatar, 'signup-metadata', true);
    END IF;

    IF v_role = 'worker' THEN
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
            payout_provider,
            payout_account_title,
            payout_account_number
        )
        VALUES (
            NEW.id,
            v_skills,
            COALESCE(NULLIF(regexp_replace(COALESCE(NEW.raw_user_meta_data->>'experience_years', ''), '[^0-9]', '', 'g'), '')::int, 1),
            COALESCE(NULLIF(regexp_replace(COALESCE(NEW.raw_user_meta_data->>'hourly_rate', ''), '[^0-9.]', '', 'g'), '')::numeric, 500),
            COALESCE(NULLIF(NEW.raw_user_meta_data->>'locality', ''), 'Mandian'),
            COALESCE(NULLIF(NEW.raw_user_meta_data->>'latitude', '')::double precision, 34.1983),
            COALESCE(NULLIF(NEW.raw_user_meta_data->>'longitude', '')::double precision, 73.2260),
            COALESCE(NULLIF(NEW.raw_user_meta_data->>'bio', ''), 'Domestic service professional'),
            false,
            'PendingVerification',
            NULLIF(NEW.raw_user_meta_data->>'cnic', ''),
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
            updated_at = now();
    END IF;

    RETURN NEW;
END;
$function$;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;

COMMIT;
