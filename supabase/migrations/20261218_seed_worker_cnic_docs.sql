-- ============================================================================
-- Migration: 20261218_seed_worker_cnic_docs.sql
-- Description: Attach uploaded sample HomeEase CNIC verification card images
--              (stored in public bucket `verification-docs/seeded/`) and align
--              `worker_profiles.cnic` numbers with the card text.
-- ============================================================================

WITH card_updates(id, cnic, cnic_doc_url) AS (
    VALUES
        ('00000000-0000-0000-0000-000000000011'::uuid, '13101-2345678-2', 'https://ppuenornykkqgdxufrkg.supabase.co/storage/v1/object/public/verification-docs/seeded/Amina_Noor.png'),
        ('00000000-0000-0000-0000-000000000012'::uuid, '13101-3456789-4', 'https://ppuenornykkqgdxufrkg.supabase.co/storage/v1/object/public/verification-docs/seeded/Sana_Gul.png'),
        ('00000000-0000-0000-0000-000000000013'::uuid, '13101-4567890-6', 'https://ppuenornykkqgdxufrkg.supabase.co/storage/v1/object/public/verification-docs/seeded/Hira_Khan.png'),
        ('00000000-0000-0000-0000-000000000014'::uuid, '13101-5678901-8', 'https://ppuenornykkqgdxufrkg.supabase.co/storage/v1/object/public/verification-docs/seeded/Farzana_Parveen.png'),
        ('00000000-0000-0000-0000-000000000015'::uuid, '13101-6789012-4', 'https://ppuenornykkqgdxufrkg.supabase.co/storage/v1/object/public/verification-docs/seeded/Nasreen_Akhtar.png'),
        ('00000000-0000-0000-0000-000000000016'::uuid, '13101-7890123-5', 'https://ppuenornykkqgdxufrkg.supabase.co/storage/v1/object/public/verification-docs/seeded/Tariq_Mehmood.png'),
        ('00000000-0000-0000-0000-000000000017'::uuid, '13101-8901234-7', 'https://ppuenornykkqgdxufrkg.supabase.co/storage/v1/object/public/verification-docs/seeded/Muhammad_Arshad.png'),
        ('00000000-0000-0000-0000-000000000018'::uuid, '13101-9012345-9', 'https://ppuenornykkqgdxufrkg.supabase.co/storage/v1/object/public/verification-docs/seeded/Gul_Zaman.png'),
        ('00000000-0000-0000-0000-000000000021'::uuid, '13101-3344556-5', 'https://ppuenornykkqgdxufrkg.supabase.co/storage/v1/object/public/verification-docs/seeded/Asif_Ali.png'),
        ('00000000-0000-0000-0000-000000000022'::uuid, '13101-4582910-1', 'https://ppuenornykkqgdxufrkg.supabase.co/storage/v1/object/public/verification-docs/seeded/Kamran_Abbasi.png')
)
UPDATE public.worker_profiles wp
SET cnic = cu.cnic,
    cnic_doc_url = cu.cnic_doc_url,
    updated_at = now()
FROM card_updates cu
WHERE wp.id = cu.id;
