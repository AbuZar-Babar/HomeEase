-- =============================================================================
-- Secure server-side arrival OTP
-- -----------------------------------------------------------------------------
-- The 4-digit arrival code used to be derived on the device from the booking
-- id, so the worker's app could compute it and web/native builds could
-- disagree. Codes now live in a table that no client can read directly:
--   * get_arrival_otp(booking)      -> only the booking's household gets the code
--   * verify_arrival_otp(booking, c) -> only the booking's worker can submit it;
--                                       on success the booking moves to in_progress.
-- Five wrong attempts lock the code until the household fetches it again.
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.booking_arrival_otps (
    booking_id      UUID PRIMARY KEY REFERENCES public.bookings(id) ON DELETE CASCADE,
    code            TEXT NOT NULL,
    failed_attempts INT  NOT NULL DEFAULT 0,
    verified_at     TIMESTAMPTZ,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- RLS on and no policies: only the SECURITY DEFINER functions below touch it.
ALTER TABLE public.booking_arrival_otps ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.booking_arrival_otps FROM anon, authenticated;

CREATE OR REPLACE FUNCTION public.get_arrival_otp(p_booking_id UUID)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_employer UUID;
    v_code     TEXT;
BEGIN
    SELECT employer_id INTO v_employer FROM public.bookings WHERE id = p_booking_id;
    IF v_employer IS NULL OR v_employer <> auth.uid() THEN
        RAISE EXCEPTION 'Only the household on this booking can view its arrival code'
            USING ERRCODE = '42501';
    END IF;

    SELECT code INTO v_code FROM public.booking_arrival_otps WHERE booking_id = p_booking_id;
    IF v_code IS NULL THEN
        v_code := lpad((floor(random() * 9000) + 1000)::INT::TEXT, 4, '0');
        INSERT INTO public.booking_arrival_otps (booking_id, code)
        VALUES (p_booking_id, v_code)
        ON CONFLICT (booking_id) DO NOTHING;
        SELECT code INTO v_code FROM public.booking_arrival_otps WHERE booking_id = p_booking_id;
    ELSE
        -- Household re-reading the code unlocks a locked code.
        UPDATE public.booking_arrival_otps SET failed_attempts = 0
        WHERE booking_id = p_booking_id AND failed_attempts >= 5;
    END IF;

    RETURN v_code;
END;
$$;

-- Returns 'verified', 'mismatch', 'locked' or 'not_ready'.
CREATE OR REPLACE FUNCTION public.verify_arrival_otp(p_booking_id UUID, p_code TEXT)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_worker UUID;
    v_status TEXT;
    v_row    public.booking_arrival_otps%ROWTYPE;
BEGIN
    SELECT worker_id, status INTO v_worker, v_status
    FROM public.bookings WHERE id = p_booking_id;
    IF v_worker IS NULL OR v_worker <> auth.uid() THEN
        RAISE EXCEPTION 'Only the worker on this booking can verify arrival'
            USING ERRCODE = '42501';
    END IF;

    IF v_status = 'in_progress' THEN
        RETURN 'verified';
    END IF;
    IF v_status <> 'accepted' THEN
        RETURN 'not_ready';
    END IF;

    SELECT * INTO v_row FROM public.booking_arrival_otps
    WHERE booking_id = p_booking_id FOR UPDATE;
    IF NOT FOUND THEN
        -- Household has not opened the code yet.
        RETURN 'not_ready';
    END IF;
    IF v_row.failed_attempts >= 5 THEN
        RETURN 'locked';
    END IF;

    IF v_row.code = trim(p_code) THEN
        UPDATE public.booking_arrival_otps SET verified_at = now(), failed_attempts = 0
        WHERE booking_id = p_booking_id;
        UPDATE public.bookings SET status = 'in_progress' WHERE id = p_booking_id;
        RETURN 'verified';
    END IF;

    UPDATE public.booking_arrival_otps SET failed_attempts = failed_attempts + 1
    WHERE booking_id = p_booking_id;
    RETURN CASE WHEN v_row.failed_attempts + 1 >= 5 THEN 'locked' ELSE 'mismatch' END;
END;
$$;

REVOKE ALL ON FUNCTION public.get_arrival_otp(UUID) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.verify_arrival_otp(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_arrival_otp(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.verify_arrival_otp(UUID, TEXT) TO authenticated;
