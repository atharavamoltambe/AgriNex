-- ============================================================
-- 006_farm_finance.sql
-- Offline-syncable expenses, income, labour, EMI reminders & subsidy documents
-- ============================================================

CREATE TABLE IF NOT EXISTS public.expenses (
    id              UUID PRIMARY KEY,
    user_id         UUID NOT NULL,
    farm_id         UUID REFERENCES public.farms(id) ON DELETE SET NULL,
    category        TEXT NOT NULL, -- seed | fertilizer | pesticide | labour | fuel | other
    amount          DOUBLE PRECISION NOT NULL CHECK (amount >= 0),
    entry_date      DATE NOT NULL DEFAULT CURRENT_DATE,
    crop_name       TEXT,
    notes           TEXT,
    receipt_path    TEXT,
    voice_note_path TEXT,
    deleted         BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_expenses_user_date ON public.expenses(user_id, entry_date DESC);

ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "expenses_own" ON public.expenses;
CREATE POLICY "expenses_own"
    ON public.expenses FOR ALL
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.income_entries (
    id              UUID PRIMARY KEY,
    user_id         UUID NOT NULL,
    farm_id         UUID REFERENCES public.farms(id) ON DELETE SET NULL,
    crop_name       TEXT NOT NULL,
    quantity_qtl    DOUBLE PRECISION NOT NULL DEFAULT 0,
    price_per_qtl   DOUBLE PRECISION NOT NULL DEFAULT 0,
    amount          DOUBLE PRECISION NOT NULL CHECK (amount >= 0),
    entry_date      DATE NOT NULL DEFAULT CURRENT_DATE,
    buyer_or_mandi  TEXT,
    notes           TEXT,
    deleted         BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_income_user_date ON public.income_entries(user_id, entry_date DESC);

ALTER TABLE public.income_entries ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "income_own" ON public.income_entries;
CREATE POLICY "income_own"
    ON public.income_entries FOR ALL
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.labour_entries (
    id              UUID PRIMARY KEY,
    user_id         UUID NOT NULL,
    farm_id         UUID REFERENCES public.farms(id) ON DELETE SET NULL,
    worker_name     TEXT NOT NULL,
    days_worked     DOUBLE PRECISION NOT NULL CHECK (days_worked > 0),
    daily_wage      DOUBLE PRECISION NOT NULL CHECK (daily_wage >= 0),
    total_amount    DOUBLE PRECISION NOT NULL CHECK (total_amount >= 0),
    work_date       DATE NOT NULL DEFAULT CURRENT_DATE,
    crop_name       TEXT,
    task_type       TEXT,
    paid            BOOLEAN NOT NULL DEFAULT TRUE,
    deleted         BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.labour_entries ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "labour_own" ON public.labour_entries;
CREATE POLICY "labour_own"
    ON public.labour_entries FOR ALL
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.reminders (
    id              UUID PRIMARY KEY,
    user_id         UUID NOT NULL,
    farm_id         UUID REFERENCES public.farms(id) ON DELETE SET NULL,
    kind            TEXT NOT NULL DEFAULT 'task', -- task | emi | sowing | spray | harvest | scheme
    title           TEXT NOT NULL,
    due_date        DATE NOT NULL,
    amount          DOUBLE PRECISION,
    notes           TEXT,
    completed       BOOLEAN NOT NULL DEFAULT FALSE,
    deleted         BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.reminders ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "reminders_own" ON public.reminders;
CREATE POLICY "reminders_own"
    ON public.reminders FOR ALL
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);
