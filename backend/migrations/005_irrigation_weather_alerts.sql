-- ============================================================
-- 005_irrigation_weather_alerts.sql
-- Irrigation logs, seasonal water budgets, unified alerts, preferences, device tokens
-- ============================================================

CREATE TABLE IF NOT EXISTS public.irrigation_logs (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL,
    farm_id         UUID REFERENCES public.farms(id) ON DELETE CASCADE,
    irrigated_date  DATE NOT NULL DEFAULT CURRENT_DATE,
    quantity_mm     DOUBLE PRECISION NOT NULL DEFAULT 0,
    quantity_liters DOUBLE PRECISION NOT NULL DEFAULT 0,
    duration_minutes INTEGER DEFAULT 60,
    method          TEXT NOT NULL DEFAULT 'Drip',
    source          TEXT NOT NULL DEFAULT 'Borewell',
    notes           TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_irrigation_logs_user_date ON public.irrigation_logs(user_id, irrigated_date DESC);

ALTER TABLE public.irrigation_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "irrigation_logs_own" ON public.irrigation_logs;
CREATE POLICY "irrigation_logs_own"
    ON public.irrigation_logs FOR ALL
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.water_budgets (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL,
    farm_id         UUID REFERENCES public.farms(id) ON DELETE CASCADE,
    crop_name       TEXT NOT NULL,
    season          TEXT NOT NULL,
    target_mm       DOUBLE PRECISION NOT NULL DEFAULT 500,
    used_mm         DOUBLE PRECISION NOT NULL DEFAULT 0,
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.water_budgets ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "water_budgets_own" ON public.water_budgets;
CREATE POLICY "water_budgets_own"
    ON public.water_budgets FOR ALL
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.alerts (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL,
    farm_id         UUID REFERENCES public.farms(id) ON DELETE CASCADE,
    type            TEXT NOT NULL, -- heavy_rain | flood | drought | heatwave | frost | water_stress | waterlogging | disease
    severity        TEXT NOT NULL DEFAULT 'medium', -- low | medium | high | critical
    title           TEXT NOT NULL,
    message         TEXT NOT NULL,
    action_advice   TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    read_at         TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_alerts_user ON public.alerts(user_id, created_at DESC);

ALTER TABLE public.alerts ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "alerts_own" ON public.alerts;
CREATE POLICY "alerts_own"
    ON public.alerts FOR ALL
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.alert_preferences (
    user_id             UUID PRIMARY KEY,
    heavy_rain          BOOLEAN NOT NULL DEFAULT TRUE,
    flood_risk          BOOLEAN NOT NULL DEFAULT TRUE,
    drought_dry_spell   BOOLEAN NOT NULL DEFAULT TRUE,
    heatwave            BOOLEAN NOT NULL DEFAULT TRUE,
    frost               BOOLEAN NOT NULL DEFAULT TRUE,
    water_stress        BOOLEAN NOT NULL DEFAULT TRUE,
    disease_outbreak    BOOLEAN NOT NULL DEFAULT TRUE,
    sms_critical_fallback BOOLEAN NOT NULL DEFAULT TRUE,
    quiet_hours_start   TEXT DEFAULT '22:00',
    quiet_hours_end     TEXT DEFAULT '06:00',
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.alert_preferences ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "alert_preferences_own" ON public.alert_preferences;
CREATE POLICY "alert_preferences_own"
    ON public.alert_preferences FOR ALL
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.device_tokens (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     UUID NOT NULL,
    token       TEXT NOT NULL,
    platform    TEXT NOT NULL DEFAULT 'android',
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT unique_user_device_token UNIQUE (user_id, token)
);

ALTER TABLE public.device_tokens ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "device_tokens_own" ON public.device_tokens;
CREATE POLICY "device_tokens_own"
    ON public.device_tokens FOR ALL
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);
