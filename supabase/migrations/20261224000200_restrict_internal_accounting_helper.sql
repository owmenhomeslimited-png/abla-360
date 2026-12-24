-- This helper is called only by owner-privileged accounting routines and triggers.
-- It is not an application RPC; do not expose accounting exclusion state to staff clients.
REVOKE EXECUTE ON FUNCTION public.is_accounting_source_excluded(text, uuid)
FROM PUBLIC, anon, authenticated;
