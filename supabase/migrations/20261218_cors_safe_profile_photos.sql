-- ============================================================================
-- Migration: 20261218_cors_safe_profile_photos.sql
-- Description: Replace seeded `randomuser.me` avatar URLs (blocked by CORS on
--              Flutter Web CanvasKit XHR) with CORS-enabled (`ACAO: *`) PNG
--              avatars from `api.dicebear.com` and sync `public.profiles`.
-- ============================================================================

UPDATE public.profile_photos pp
SET photo_url = 'https://api.dicebear.com/9.x/avataaars/png?seed=' ||
        regexp_replace(coalesce(nullif(trim(p.full_name), ''), p.id::text), '[^a-zA-Z0-9]+', '', 'g') ||
        '_' || substring(p.id::text from 1 for 6) ||
        '&size=256&backgroundColor=b6e3f4,c0aede,d1d4f9,ffd5dc,ffdfbf',
    storage_path = 'seeded/dicebear_' || substring(p.id::text from 1 for 8) || '.png',
    uploaded_at = now()
FROM public.profiles p
WHERE pp.user_id = p.id
  AND pp.is_active = true
  AND pp.photo_url LIKE 'https://randomuser.me/%';
