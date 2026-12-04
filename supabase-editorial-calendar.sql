-- Mit Verlaub Redaktion: Aufnahmekalender und Abwesenheiten
-- Bereits direkt auf dem Supabase-Projekt angewendet.

ALTER TABLE public.episodes
  ADD COLUMN IF NOT EXISTS release_date date;

CREATE TABLE IF NOT EXISTS public.editorial_absences (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  person text NOT NULL CHECK (person IN ('Patrick', 'Rahel')),
  start_date date NOT NULL,
  end_date date NOT NULL,
  note text NOT NULL DEFAULT '',
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT editorial_absences_valid_dates CHECK (end_date >= start_date)
);

ALTER TABLE public.editorial_absences ENABLE ROW LEVEL SECURITY;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.editorial_absences TO authenticated;

DROP POLICY IF EXISTS "Authenticated users can manage editorial absences" ON public.editorial_absences;
CREATE POLICY "Authenticated users can manage editorial absences"
  ON public.editorial_absences FOR ALL TO authenticated
  USING (true) WITH CHECK (true);

-- Der aktuell offene Folgenentwurf bekommt den nächsten Montag.
UPDATE public.episodes
SET release_date = (date_trunc('week', current_date)::date + 7)
WHERE episode_number = (
  SELECT max(episode_number) FROM public.episodes WHERE status <> 'published'
) AND release_date IS NULL;

-- Weitere noch nicht terminierte Entwürfe werden auf aufeinanderfolgende Montage gelegt.
WITH unscheduled AS (
  SELECT id, row_number() OVER (ORDER BY episode_number) AS rn
  FROM public.episodes
  WHERE status <> 'published' AND release_date IS NULL
)
UPDATE public.episodes e
SET release_date = (date_trunc('week', current_date)::date + 7) + ((u.rn - 1) * 7)::integer
FROM unscheduled u
WHERE e.id = u.id;
