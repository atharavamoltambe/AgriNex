-- ============================================================
-- 004_agronomy_reference_tables.sql
-- Reference tables for crop planning, sowing, costs, pesticide safety, and schemes
-- ============================================================

CREATE TABLE IF NOT EXISTS public.crop_calendar (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    crop_name       TEXT NOT NULL,
    region          TEXT NOT NULL,
    season          TEXT NOT NULL,
    sow_start_mmdd  TEXT NOT NULL, -- e.g. '06-15'
    sow_end_mmdd    TEXT NOT NULL, -- e.g. '07-20'
    varieties       TEXT[] DEFAULT '{}',
    notes           TEXT
);

CREATE TABLE IF NOT EXISTS public.crop_costs (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    crop_name           TEXT NOT NULL,
    region              TEXT NOT NULL DEFAULT 'All India',
    seed_cost_acre      DOUBLE PRECISION NOT NULL DEFAULT 0,
    fertilizer_cost_acre DOUBLE PRECISION NOT NULL DEFAULT 0,
    pesticide_cost_acre DOUBLE PRECISION NOT NULL DEFAULT 0,
    labour_cost_acre    DOUBLE PRECISION NOT NULL DEFAULT 0,
    irrigation_cost_acre DOUBLE PRECISION NOT NULL DEFAULT 0,
    expected_yield_qtl_acre DOUBLE PRECISION NOT NULL DEFAULT 10,
    avg_mandi_price_qtl DOUBLE PRECISION NOT NULL DEFAULT 2200
);

CREATE TABLE IF NOT EXISTS public.seed_treatments (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    crop_name   TEXT NOT NULL,
    treatment   TEXT NOT NULL,
    dose        TEXT NOT NULL,
    notes       TEXT
);

CREATE TABLE IF NOT EXISTS public.schemes (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name                TEXT NOT NULL,
    description         TEXT NOT NULL,
    benefit_summary     TEXT NOT NULL,
    eligibility_rules   JSONB NOT NULL DEFAULT '{}'::jsonb,
    documents_required  TEXT[] NOT NULL DEFAULT '{}',
    last_date           DATE,
    scope               TEXT NOT NULL DEFAULT 'National',
    state               TEXT,
    official_link       TEXT,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.crop_calendar ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crop_costs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.seed_treatments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.schemes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "ref_read_authenticated_cal" ON public.crop_calendar;
CREATE POLICY "ref_read_authenticated_cal" ON public.crop_calendar FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "ref_read_authenticated_cost" ON public.crop_costs;
CREATE POLICY "ref_read_authenticated_cost" ON public.crop_costs FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "ref_read_authenticated_seed" ON public.seed_treatments;
CREATE POLICY "ref_read_authenticated_seed" ON public.seed_treatments FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "ref_read_authenticated_schemes" ON public.schemes;
CREATE POLICY "ref_read_authenticated_schemes" ON public.schemes FOR SELECT TO authenticated USING (true);

-- Seed core crops
INSERT INTO public.crops (crop_name, scientific_name, season, growth_season, duration_days, water_requirement, water_need_mm, seed_rate_per_acre, seed_unit, ideal_temp_min, ideal_temp_max, ideal_rainfall_mm, description, crop_type)
VALUES
  ('Soybean', 'Glycine max', 'Kharif', 'Monsoon', 100, 'Medium', 480, 30, 'kg', 20, 34, 700, 'Short-duration Kharif oilseed well suited for black cotton soils.', 'Oilseed'),
  ('Rice', 'Oryza sativa', 'Kharif', 'Monsoon', 135, 'High', 1100, 20, 'kg', 21, 36, 1200, 'Staple Kharif cereal suited to alluvial and clayey soils with assured water.', 'Cereal'),
  ('Wheat', 'Triticum aestivum', 'Rabi', 'Winter', 125, 'Medium', 420, 45, 'kg', 12, 26, 350, 'Primary Rabi cereal crop for cool winter growing conditions.', 'Cereal'),
  ('Cotton', 'Gossypium hirsutum', 'Kharif', 'Monsoon', 165, 'Medium', 650, 2, 'kg', 21, 38, 750, 'Deep-rooted Kharif cash crop thriving in well-drained black soil.', 'Fiber'),
  ('Maize', 'Zea mays', 'Kharif', 'Monsoon', 105, 'Medium', 500, 8, 'kg', 18, 34, 650, 'Versatile cereal crop with strong fodder and grain demand.', 'Cereal'),
  ('Chickpea', 'Cicer arietinum', 'Rabi', 'Winter', 110, 'Low', 280, 32, 'kg', 14, 28, 300, 'Drought-resilient Rabi pulse ideal for residual soil moisture.', 'Pulse'),
  ('Onion', 'Allium cepa', 'Rabi', 'Winter', 115, 'Medium', 450, 3.5, 'kg', 13, 30, 400, 'High-value horticultural crop with strong storage and mandi demand.', 'Vegetable'),
  ('Moong (Green Gram)', 'Vigna radiata', 'Zaid', 'Summer', 70, 'Low', 260, 8, 'kg', 24, 38, 300, 'Fast-maturing summer pulse fixing atmospheric nitrogen.', 'Pulse')
ON CONFLICT (crop_name) DO NOTHING;

-- Seed active government schemes
INSERT INTO public.schemes (name, description, benefit_summary, eligibility_rules, documents_required, scope, official_link)
VALUES
  ('PM-KISAN Samman Nidhi', 'Direct income support for landholding farmer families across India.', 'Rs. 6,000/year in 3 equal instalments of Rs. 2,000', '{"min_area_acre": 0.1}'::jsonb, ARRAY['Aadhaar Card', 'Land Record (7/12 or Khatauni)', 'Bank Passbook'], 'National', 'https://pmkisan.gov.in'),
  ('PM Fasal Bima Yojana (PMFBY)', 'Crop insurance against natural calamities, pests, and post-harvest losses.', 'Subsidized premium: 2% Kharif, 1.5% Rabi, 5% commercial/horticultural', '{"seasons": ["Kharif", "Rabi"]}'::jsonb, ARRAY['Aadhaar Card', 'Land Record', 'Sowing Certificate', 'Bank Account'], 'National', 'https://pmfby.gov.in'),
  ('PM Krishi Sinchayee Yojana (Micro-Irrigation)', 'Subsidy for installing drip and sprinkler irrigation systems.', 'Up to 55% subsidy for small & marginal farmers', '{"irrigation": ["Drip", "Sprinkler"]}'::jsonb, ARRAY['Aadhaar Card', '7/12 Extract', 'Quotation from Approved Vendor', 'Bank Passbook'], 'National', 'https://pmksy.gov.in'),
  ('Kisan Credit Card (KCC)', 'Low-interest short-term crop loans for seeds, fertilizers, and farm operations.', '4% effective interest rate on prompt repayment up to Rs. 3 lakh', '{}'::jsonb, ARRAY['Aadhaar Card', 'PAN Card', 'Land Ownership Proof', 'Passport Photo'], 'National', 'https://www.myscheme.gov.in')
ON CONFLICT DO NOTHING;
