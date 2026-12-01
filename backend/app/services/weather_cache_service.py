"""
Unified grid-cached Weather Service shared by Irrigation, Sowing, Weather Alerts, and Today endpoints.
Caches Open-Meteo 7-day forecasts per ~11 km grid cell (0.1 deg) for 3 hours to conserve API quota.
"""

import time
from typing import Dict, Tuple

from app.irrigation.models import WeatherForecastData
from app.irrigation.weather_service import WeatherService

_CACHE_TTL_SECONDS = 3 * 60 * 60  # 3 hours
_FORECAST_CACHE: Dict[Tuple[float, float], Tuple[float, WeatherForecastData]] = {}


class CachedWeatherService:
    @staticmethod
    def get_forecast(latitude: float, longitude: float) -> WeatherForecastData:
        cell = (round(float(latitude), 1), round(float(longitude), 1))
        now = time.monotonic()
        cached = _FORECAST_CACHE.get(cell)
        if cached and (now - cached[0]) < _CACHE_TTL_SECONDS:
            return cached[1]

        forecast = WeatherService.fetch_forecast(cell[0], cell[1])
        _FORECAST_CACHE[cell] = (now, forecast)
        return forecast

    @staticmethod
    def clear_cache() -> None:
        _FORECAST_CACHE.clear()
