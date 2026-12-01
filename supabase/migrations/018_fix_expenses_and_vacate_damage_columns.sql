-- Migration 018: Ensure public.expenses and public.tenants support vacate damage deductions
-- Safe, idempotent migration for production Supabase databases.

-- 1. Align public.expenses columns used by server.ts (/api/expenses & /api/tenants/:id/vacate)
ALTER TABLE IF EXISTS public.expenses
  ADD COLUMN IF NOT EXISTS quantity INTEGER NOT NULL DEFAULT 1,
  ADD COLUMN IF NOT EXISTS expense_month TEXT,
  ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'Completed',
  ADD COLUMN IF NOT EXISTS recorded_by TEXT;

CREATE INDEX IF NOT EXISTS idx_expenses_property_name ON public.expenses (LOWER(property_name));
CREATE INDEX IF NOT EXISTS idx_expenses_created_at ON public.expenses (created_at DESC);

-- 2. Idempotently ensure tenant vacate & deposit settlement columns exist (from Migration 016)
ALTER TABLE IF EXISTS public.tenants
  ADD COLUMN IF NOT EXISTS tenancy_status TEXT NOT NULL DEFAULT 'Active',
  ADD COLUMN IF NOT EXISTS vacated_at TEXT,
  ADD COLUMN IF NOT EXISTS deposit_status TEXT NOT NULL DEFAULT 'Held',
  ADD COLUMN IF NOT EXISTS deposit_returned_amount NUMERIC(12,2) NOT NULL DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS deposit_deduction_amount NUMERIC(12,2) NOT NULL DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS deposit_damage_notes TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS deposit_settled_at TEXT,
  ADD COLUMN IF NOT EXISTS deposit_settled_by TEXT;

-- 3. Ensure RLS policy permits authenticated and service-role writes on public.expenses
ALTER TABLE IF EXISTS public.expenses ENABLE ROW LEVEL SECURITY;
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables
    WHERE table_schema = 'public' AND table_name = 'expenses'
  ) THEN
    DROP POLICY IF EXISTS "Allow authenticated full access on expenses" ON public.expenses;
    CREATE POLICY "Allow authenticated full access on expenses"
      ON public.expenses
      FOR ALL
      TO authenticated, anon
      USING (true)
      WITH CHECK (true);
  END IF;
END $$;
