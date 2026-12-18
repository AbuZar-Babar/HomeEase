-- ============================================================================
-- Migration: 20261218_realtime_chat_inbox.sql
-- Description: Enable two-way canonical Realtime chat, read receipts,
--              photo attachments ('chat-attachments' bucket), and canonicalize
--              existing single-sided conversation_id rows.
-- ============================================================================

-- 1. Extend public.chat_messages with attachment_url & is_read
ALTER TABLE public.chat_messages
    ADD COLUMN IF NOT EXISTS attachment_url TEXT,
    ADD COLUMN IF NOT EXISTS is_read BOOLEAN NOT NULL DEFAULT false;

CREATE INDEX IF NOT EXISTS idx_chat_messages_recipient_unread
    ON public.chat_messages(recipient_id, is_read, created_at DESC);

-- 2. Allow recipients to mark incoming messages as read
DROP POLICY IF EXISTS "Recipients can mark messages read" ON public.chat_messages;
CREATE POLICY "Recipients can mark messages read"
    ON public.chat_messages FOR UPDATE
    TO authenticated
    USING ((SELECT auth.uid()) = recipient_id)
    WITH CHECK ((SELECT auth.uid()) = recipient_id);

-- 3. Enable Supabase Realtime on public.chat_messages
ALTER TABLE public.chat_messages REPLICA IDENTITY FULL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime'
          AND schemaname = 'public'
          AND tablename = 'chat_messages'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.chat_messages;
    END IF;
END $$;

-- 4. Create public storage bucket 'chat-attachments' & RLS policies
INSERT INTO storage.buckets (id, name, public)
VALUES ('chat-attachments', 'chat-attachments', true)
ON CONFLICT (id) DO UPDATE SET public = true;

DROP POLICY IF EXISTS "Public read access for chat-attachments" ON storage.objects;
CREATE POLICY "Public read access for chat-attachments"
    ON storage.objects FOR SELECT
    TO public
    USING (bucket_id = 'chat-attachments');

DROP POLICY IF EXISTS "Authenticated upload access for chat-attachments" ON storage.objects;
CREATE POLICY "Authenticated upload access for chat-attachments"
    ON storage.objects FOR INSERT
    TO authenticated
    WITH CHECK (bucket_id = 'chat-attachments');

DROP POLICY IF EXISTS "Authenticated update access for chat-attachments" ON storage.objects;
CREATE POLICY "Authenticated update access for chat-attachments"
    ON storage.objects FOR UPDATE
    TO authenticated
    USING (bucket_id = 'chat-attachments')
    WITH CHECK (bucket_id = 'chat-attachments');

-- 5. Backfill existing legacy conv_<recipient_id> rows to canonical conv_<min>_<max>
UPDATE public.chat_messages
SET conversation_id = 'conv_' || LEAST(sender_id::text, recipient_id::text) || '_' || GREATEST(sender_id::text, recipient_id::text)
WHERE recipient_id IS NOT NULL
  AND sender_id IS NOT NULL
  AND conversation_id = 'conv_' || recipient_id::text;
