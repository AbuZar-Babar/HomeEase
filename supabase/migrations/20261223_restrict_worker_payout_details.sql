-- Booking creation is self-service, so booking existence cannot authorize access.
REVOKE SELECT (payout_account_title, payout_account_number)
    ON public.worker_profiles FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.get_worker_payout_details(p_worker_id uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
    SELECT jsonb_build_object(
        'payout_account_title', w.payout_account_title,
        'payout_account_number', w.payout_account_number
    )
    FROM public.worker_profiles w
    WHERE w.id = p_worker_id
      AND (auth.uid() = w.id OR homeease_private.is_admin());
$$;
REVOKE ALL ON FUNCTION public.get_worker_payout_details(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_worker_payout_details(uuid) TO authenticated;

REVOKE SELECT ON public.profiles FROM PUBLIC, anon, authenticated;
REVOKE SELECT (email, phone) ON public.profiles FROM PUBLIC, anon, authenticated;
GRANT SELECT (id, full_name, role, avatar_url, created_at, updated_at)
    ON public.profiles TO authenticated;

CREATE OR REPLACE FUNCTION public.get_private_profile(p_user_id uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT to_jsonb(p) FROM public.profiles p
    WHERE p.id = p_user_id AND (p.id = auth.uid() OR homeease_private.is_admin());
$$;
REVOKE ALL ON FUNCTION public.get_private_profile(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_private_profile(uuid) TO authenticated;
