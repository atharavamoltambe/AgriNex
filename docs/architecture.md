# Beej2Bazaar Architecture & Mobile App Guide

## Overview

Beej2Bazaar uses a single **FastAPI + Supabase** backend powering both the existing **React web app (`frontend/`)** and the new **Flutter mobile app (`mobile/`)**.

- **Backend (`backend/`)**: FastAPI REST API, OpenAPI schema at `/openapi.json`, Supabase (Postgres + Auth + Private Storage), Open-Meteo grid-cached weather, PyFAO evapotranspiration math, and optional Gemini vision/explanations.
- **Mobile (`mobile/`)**: Flutter (Dart) with `go_router`, `provider`, `flutter_secure_storage`, `sqflite` offline cache & sync queue, and `flutter_localizations` (`en`, `hi`, `mr`).
- **Web (`frontend/`)**: Existing React + Vite + TypeScript web application.
- **Shared (`packages/`)**:
  - `packages/api-client/`: OpenAPI schema export (`openapi.json`) and TypeScript generation script.
  - `packages/shared/`: Shared domain constants (`constants.json`).

## Database Setup (Supabase)

Run the SQL migrations in order inside your Supabase SQL Editor:
1. `backend/migrations/001_core_profiles_and_crops.sql`
2. `backend/migrations/002_community.sql`
3. `backend/migrations/003_farms_and_soil.sql`
4. `backend/migrations/004_agronomy_reference_tables.sql`
5. `backend/migrations/005_irrigation_weather_alerts.sql`
6. `backend/migrations/006_farm_finance.sql`
