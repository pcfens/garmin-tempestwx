# Tempest Weather Glance for Garmin

A Garmin Connect IQ widget that displays current weather conditions from your personal [Tempest weather station](https://tempest.earth) directly on your watch.

## Who is this for?

This app is designed for Tempest weather station owners who want quick access to their own station's data on their wrist. It pulls data exclusively from the Tempest API — it does not use any other weather source and does not show conditions for your GPS location. If you don't own a Tempest station, this app won't be useful to you.

## Features

### Glance View
- Current temperature and station name
- Dew point comfort bar — a color-coded gauge showing humidity comfort level based on the current dew point (green = dry/pleasant, yellow = noticeable, orange = humid, red = oppressive)
- Context-aware second line showing the most relevant current conditions:
  - Lightning alerts with time since last strike and distance (if detected within 3 hours)
  - Rain rate when actively raining
  - Wind speed when significant (can be disabled in settings)
  - Dew point as fallback when conditions are calm
  - UV index when elevated

### Detail View (tap the glance)
- Station name
- Temperature and feels-like temperature
- Relative humidity and dew point
- Wind speed and direction (if enabled)
- Barometric pressure
- Today's rain accumulation and current rain rate
- UV index
- Lightning activity — time since last strike, distance, and strike count (within 24 hours)

### Background Updates
- Fetches fresh data every 30 minutes in the background so the glance always has recent data ready
- Persists cached data so the display is instant even after a watch restart
- Refreshes every 5 minutes while you're actively viewing the glance
- Fetches fresh data each time you open the glance or detail view

## Setup

1. Install the app on your Garmin watch
2. Open the app settings in Garmin Connect Mobile (or Garmin Express)
3. Enter your **Tempest Access Token** — generate one at [tempestwx.com](https://tempestwx.com) under Settings > Data Authorizations > Create Token
4. Enter your **Station ID** — find this in the Tempest app or web interface URL

### Settings

| Setting              | Description                                                                     |
| -------------------- | ------------------------------------------------------------------------------- |
| Tempest Access Token | Your personal API token from tempestwx.com                                      |
| Station ID           | The numeric ID of your Tempest station                                          |
| Show Wind Data       | Toggle wind display on/off (useful if your station's wind sensor is obstructed) |

## Unit Handling

The app reads the unit preferences configured on your Tempest station (temperature in °F/°C, wind in mph/kph/kts/m/s, pressure in inHg/mb, precipitation in in/mm, distance in mi/km). The raw observation data from the API is in metric, and the app converts values to match your station's configured units.

## API

This app uses a single endpoint from the Tempest REST API:

```
GET https://swd.weatherflow.com/swd/rest/observations/station/{station_id}?api_key={token}
```

No other external services or weather sources are used.

## Development

### Local Testing

To test in the Connect IQ simulator with your own credentials:

1. Edit `resources-debug/properties.xml` with your API token and station ID
2. Uncomment the `base.resourcePath` line in `monkey.jungle`
3. Build and run in the simulator
4. Re-comment the line before building for release

The `resources-debug/properties.xml` file is gitignored to keep your credentials out of source control.

## Supported Devices

- Fenix 8 (43mm, 47mm)
- Fenix 8 Pro (47mm)
- Venu 4 (41mm, 45mm)
- Venu X1
- Vivoactive 6

## License

This project is licensed under the Apache License 2.0. See [LICENSE](LICENSE) for the full text.
