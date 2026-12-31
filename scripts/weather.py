#!/usr/bin/env python3
"""Fetch Open-Meteo data in the format used by the shell weather view."""
import json
from datetime import datetime
import sys
import urllib.parse
import urllib.request


def get(url, params=None):
    if params:
        url += '?' + urllib.parse.urlencode(params)
    request = urllib.request.Request(url, headers={'User-Agent': 'quickshell-dots/1.0'})
    with urllib.request.urlopen(request, timeout=8) as response:
        return json.load(response)


def code(value):
    if value == 0: return 113
    if value in (1, 2): return 116
    if value == 3: return 122
    if value in (45, 48): return 143
    if value in (95, 96, 99): return 389
    if value in (71, 73, 75, 77, 85, 86): return 326
    if value in (56, 57, 66, 67): return 317
    return 353


def main():
    location = sys.argv[1].strip()
    if location:
        parts = [part.strip() for part in location.split(',')]
        places = get('https://geocoding-api.open-meteo.com/v1/search',
                     {'name': parts[0], 'count': 10, 'language': 'en', 'format': 'json'}).get('results', [])
        if len(parts) > 1:
            matching = [p for p in places if parts[1].casefold() in (p.get('country', '').casefold(), p.get('country_code', '').casefold())]
            places = matching
        if not places:
            raise ValueError('Location not found: ' + location)
        place = places[0]
        lat, lon = place['latitude'], place['longitude']
        city, country = place['name'], place.get('country', '')
    else:
        place = get('https://ipapi.co/json/')
        lat, lon = place['latitude'], place['longitude']
        city, country = place.get('city', ''), place.get('country_name', '')
    data = get('https://api.open-meteo.com/v1/forecast', {
        'latitude': lat, 'longitude': lon, 'timezone': 'auto', 'forecast_days': 3,
        'current': 'temperature_2m,relative_humidity_2m,apparent_temperature,precipitation,weather_code,pressure_msl,wind_speed_10m,wind_direction_10m',
        'hourly': 'visibility,uv_index,wind_gusts_10m,precipitation_probability,weather_code',
        'daily': 'temperature_2m_max,temperature_2m_min,sunshine_duration',
    })
    c, h, daily = data['current'], data['hourly'], data['daily']
    index = min(range(len(h['time'])), key=lambda i: abs(datetime.fromisoformat(h['time'][i]).timestamp() - datetime.fromisoformat(c['time']).timestamp()))
    direction = ['N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', 'S', 'SSO', 'SO', 'OSO', 'O', 'ONO', 'NO', 'NNO'][round(c['wind_direction_10m'] / 22.5) % 16]
    current = {'temp_C': round(c['temperature_2m']), 'FeelsLikeC': str(round(c['apparent_temperature'])),
               'humidity': c['relative_humidity_2m'], 'windspeedKmph': round(c['wind_speed_10m']),
               'weatherCode': code(c['weather_code']), 'weatherDesc': [{'value': {113: 'Despejado', 116: 'Parcialmente nublado', 122: 'Nublado', 143: 'Niebla', 389: 'Tormenta', 326: 'Nieve', 317: 'Aguanieve', 353: 'Lluvia'}.get(code(c['weather_code']), '')}], 'precipMM': c['precipitation'],
               'uvIndex': round(h['uv_index'][index] or 0), 'pressure': round(c['pressure_msl']),
               'visibility': round((h['visibility'][index] or 0) / 1000), 'winddir16Point': direction}
    weather = []
    for i, day in enumerate(daily['time']):
        hours = []
        for j, stamp in enumerate(h['time']):
            if stamp.startswith(day):
                hours.append({'time': int(stamp[11:13]) * 100, 'weatherCode': code(h['weather_code'][j]),
                              'WindGustKmph': h['wind_gusts_10m'][j], 'chanceofrain': h['precipitation_probability'][j]})
        weather.append({'date': day, 'mintempC': round(daily['temperature_2m_min'][i]),
                        'maxtempC': round(daily['temperature_2m_max'][i]),
                        'sunHour': (daily['sunshine_duration'][i] or 0) / 3600, 'hourly': hours})
    print(json.dumps({'current_condition': [current], 'weather': weather,
                      'nearest_area': [{'areaName': [{'value': city}], 'country': [{'value': country}]}]}))


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, KeyError, IndexError, TypeError) as error:
        print('Weather update failed: ' + str(error), file=sys.stderr)
        sys.exit(1)
