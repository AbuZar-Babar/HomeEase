-- ============================================================================
-- Migration: 20261216_worker_cnic_gate.sql
-- Description: Add cnic_doc_url to public.worker_profiles and create
--              verification-docs Storage bucket with RLS policies.
-- ============================================================================

ALTER TABLE public.worker_profiles
    ADD COLUMN IF NOT EXISTS cnic_doc_url TEXT;

INSERT INTO storage.buckets (id, name, public)
VALUES ('verification-docs', 'verification-docs', true)
ON CONFLICT (id) DO UPDATE SET public = true;

DROP POLICY IF EXISTS "Public read access for verification-docs" ON storage.objects;
CREATE POLICY "Public read access for verification-docs"
    ON storage.objects FOR SELECT TO public
    USING (bucket_id = 'verification-docs');

DROP POLICY IF EXISTS "Authenticated upload access for verification-docs" ON storage.objects;
DROP POLICY IF EXISTS "Public upload access for verification-docs" ON storage.objects;
CREATE POLICY "Public upload access for verification-docs"
    ON storage.objects FOR INSERT TO anon, authenticated
    WITH CHECK (bucket_id = 'verification-docs');

DROP POLICY IF EXISTS "Authenticated update access for verification-docs" ON storage.objects;
CREATE POLICY "Authenticated update access for verification-docs"
    ON storage.objects FOR UPDATE TO authenticated
    USING (bucket_id = 'verification-docs')
    WITH CHECK (bucket_id = 'verification-docs');
