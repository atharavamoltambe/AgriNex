-- ============================================================
-- 001_core_profiles_and_crops.sql
-- Core Beej2Bazaar tables (profiles, crops, disease reports & alerts)
-- ============================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Profiles
CREATE TABLE IF NOT EXISTS public.profiles (
    id                  UUID PRIMARY KEY,
    full_name           TEXT,
    phone               TEXT,
    language            TEXT NOT NULL DEFAULT 'English',
    state               TEXT,
    district            TEXT,
    taluka              TEXT,
    village             TEXT,
    avatar_url          TEXT,
    farm_size           DOUBLE PRECISION,
    farm_unit           TEXT DEFAULT 'acre',
    soil_type           TEXT,
    irrigation          TEXT,
    current_crop_id     UUID,
    growth_stage        TEXT,
    sowing_date         DATE,
    expected_harvest    DATE,
    latitude            DOUBLE PRECISION,
    longitude           DOUBLE PRECISION,
    farming_goals       TEXT[] DEFAULT '{}',
    onboarding_completed BOOLEAN NOT NULL DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "profiles_select_own" ON public.profiles;
CREATE POLICY "profiles_select_own"
    ON public.profiles FOR SELECT
    TO authenticated
    USING (auth.uid() = id);

DROP POLICY IF EXISTS "profiles_insert_own" ON public.profiles;
CREATE POLICY "profiles_insert_own"
    ON public.profiles FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "profiles_update_own" ON public.profiles;
CREATE POLICY "profiles_update_own"
    ON public.profiles FOR UPDATE
    TO authenticated
    USING (auth.uid() = id)
    WITH CHECK (auth.uid() = id);

-- 2. Crops master catalog
CREATE TABLE IF NOT EXISTS public.crops (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    crop_name           TEXT NOT NULL UNIQUE,
    scientific_name     TEXT,
    season              TEXT NOT NULL,
    growth_season       TEXT,
    duration_days       INTEGER NOT NULL DEFAULT 120,
    water_requirement   TEXT NOT NULL DEFAULT 'Medium',
    water_need_mm       DOUBLE PRECISION DEFAULT 500,
    seed_rate_per_acre  DOUBLE PRECISION DEFAULT 15,
    seed_unit           TEXT DEFAULT 'kg',
    soil_types          TEXT[],
    ideal_temp_min      DOUBLE PRECISION DEFAULT 18,
    ideal_temp_max      DOUBLE PRECISION DEFAULT 35,
    ideal_rainfall_mm   DOUBLE PRECISION DEFAULT 700,
    description         TEXT,
    crop_type           TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.crops ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "crops_select_authenticated" ON public.crops;
CREATE POLICY "crops_select_authenticated"
    ON public.crops FOR SELECT
    TO authenticated
    USING (true);

-- 3. Disease reports
CREATE TABLE IF NOT EXISTS public.disease_reports (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    reported_by     UUID NOT NULL,
    farm_id         UUID,
    crop_id         UUID REFERENCES public.crops(id) ON DELETE SET NULL,
    image_url       TEXT,
    image_urls      TEXT[] DEFAULT '{}',
    disease_name    TEXT NOT NULL,
    deficiency      TEXT,
    confidence      INTEGER NOT NULL DEFAULT 0,
    severity        TEXT DEFAULT 'Low',
    ai_response     JSONB,
    status          TEXT NOT NULL DEFAULT 'completed',
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_disease_reports_user ON public.disease_reports(reported_by, created_at DESC);

ALTER TABLE public.disease_reports ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "disease_reports_select_own" ON public.disease_reports;
CREATE POLICY "disease_reports_select_own"
    ON public.disease_reports FOR SELECT
    TO authenticated
    USING (auth.uid() = reported_by);

DROP POLICY IF EXISTS "disease_reports_insert_own" ON public.disease_reports;
CREATE POLICY "disease_reports_insert_own"
    ON public.disease_reports FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = reported_by);

-- 4. Disease alerts & user notifications
CREATE TABLE IF NOT EXISTS public.disease_alerts (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    crop_id         UUID REFERENCES public.crops(id) ON DELETE SET NULL,
    district        TEXT NOT NULL,
    disease_name    TEXT NOT NULL,
    severity        TEXT NOT NULL DEFAULT 'Medium',
    report_count    INTEGER NOT NULL DEFAULT 1,
    message         TEXT NOT NULL,
    status          TEXT NOT NULL DEFAULT 'active',
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.disease_alerts ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "disease_alerts_select_authenticated" ON public.disease_alerts;
CREATE POLICY "disease_alerts_select_authenticated"
    ON public.disease_alerts FOR SELECT
    TO authenticated
    USING (true);

CREATE TABLE IF NOT EXISTS public.disease_alert_notifications (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     UUID NOT NULL,
    alert_id    UUID NOT NULL REFERENCES public.disease_alerts(id) ON DELETE CASCADE,
    is_read     BOOLEAN NOT NULL DEFAULT FALSE,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_disease_alert_notifications_user
    ON public.disease_alert_notifications(user_id, is_read, created_at DESC);

ALTER TABLE public.disease_alert_notifications ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "disease_alert_notifications_select_own" ON public.disease_alert_notifications;
CREATE POLICY "disease_alert_notifications_select_own"
    ON public.disease_alert_notifications FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "disease_alert_notifications_update_own" ON public.disease_alert_notifications;
CREATE POLICY "disease_alert_notifications_update_own"
    ON public.disease_alert_notifications FOR UPDATE
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);
