-- Add the supported football match formats from 5v5 through 8v8.
-- Existing match rows are preserved; their format values are already 5v5 or 7v7.

BEGIN;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'matches_format_allowed'
      AND conrelid = 'public.matches'::regclass
  ) THEN
    ALTER TABLE public.matches
      ADD CONSTRAINT matches_format_allowed
      CHECK (format IN ('5v5', '6v6', '7v7', '8v8'))
      NOT VALID;
  END IF;
END;
$$;

ALTER TABLE public.matches
  VALIDATE CONSTRAINT matches_format_allowed;

COMMENT ON CONSTRAINT matches_format_allowed ON public.matches IS
  'Allowed football match formats: 5v5, 6v6, 7v7, 8v8.';

COMMIT;
