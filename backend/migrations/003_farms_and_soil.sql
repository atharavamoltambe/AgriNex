-- ============================================================
-- 003_farms_and_soil.sql
-- Multi-farm plots, soil profiles, and private storage buckets
-- ============================================================

CREATE TABLE IF NOT EXISTS public.farms (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL,
    name            TEXT NOT NULL,
    lat             DOUBLE PRECISION,
    lng             DOUBLE PRECISION,
    area_value      DOUBLE PRECISION NOT NULL DEFAULT 1.0,
    area_unit       TEXT NOT NULL DEFAULT 'acre',
    water_source    TEXT NOT NULL DEFAULT 'Borewell',
    irrigation_method TEXT NOT NULL DEFAULT 'Drip',
    pump_hp         DOUBLE PRECISION DEFAULT 5.0,
    power_hours_start TEXT DEFAULT '22:00',
    power_hours_end   TEXT DEFAULT '06:00',
    village         TEXT,
    taluka          TEXT,
    district        TEXT,
    state           TEXT,
    current_crop_name TEXT,
    current_crop_id UUID,
    sowing_date     DATE,
    growth_stage    TEXT DEFAULT 'Vegetative',
    is_primary      BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_area_unit CHECK (area_unit IN ('acre', 'hectare', 'bigha', 'guntha'))
);

CREATE INDEX IF NOT EXISTS idx_farms_user_id ON public.farms(user_id);

ALTER TABLE public.farms ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "farms_all_own" ON public.farms;
CREATE POLICY "farms_all_own"
    ON public.farms FOR ALL
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.soil_profiles (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    farm_id             UUID NOT NULL REFERENCES public.farms(id) ON DELETE CASCADE,
    user_id             UUID NOT NULL,
    soil_type           TEXT NOT NULL DEFAULT 'Black',
    previous_crop       TEXT,
    ph                  DOUBLE PRECISION,
    n                   DOUBLE PRECISION,
    p                   DOUBLE PRECISION,
    k                   DOUBLE PRECISION,
    oc                  DOUBLE PRECISION,
    source              TEXT NOT NULL DEFAULT 'manual',
    report_file_path    TEXT,
    tested_on           DATE,
    confirmed_by_farmer BOOLEAN NOT NULL DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_soil_source CHECK (source IN ('report', 'manual'))
);

CREATE INDEX IF NOT EXISTS idx_soil_profiles_farm_id ON public.soil_profiles(farm_id);

ALTER TABLE public.soil_profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "soil_profiles_all_own" ON public.soil_profiles;
CREATE POLICY "soil_profiles_all_own"
    ON public.soil_profiles FOR ALL
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

-- Private Supabase storage buckets (soil-reports and disease-images)
INSERT INTO storage.buckets (id, name, public)
VALUES ('soil-reports', 'soil-reports', false),
       ('disease-images', 'disease-images', false)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "soil_reports_own_objects" ON storage.objects;
CREATE POLICY "soil_reports_own_objects"
    ON storage.objects FOR ALL
    TO authenticated
    USING (bucket_id IN ('soil-reports', 'disease-images') AND (storage.foldername(name))[1] = auth.uid()::text)
    WITH CHECK (bucket_id IN ('soil-reports', 'disease-images') AND (storage.foldername(name))[1] = auth.uid()::text);
