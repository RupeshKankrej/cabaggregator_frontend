# Cab Aggregator (Flutter app)

Compare Ola, Uber and Rapido fares for one trip, then open the provider you pick
with the trip filled in. For phones and tablets, on Android and iOS, light and dark.

Fares come from a separate Spring Boot backend, `cabaggregator`.

> **The fares are not real yet.** The backend's three providers are stand-ins that
> work out a price from the road distance. No request goes to Ola, Uber or Rapido.

![Home, map and fares on a phone, and fares on a tablet, in light and dark. Sample data.](docs/screenshots/overview.png)

## Try it without keys or a server

```sh
flutter run --dart-define=USE_MOCK=true
```

This uses sample places in Bengaluru, a drawn map and made-up fares, all labelled as samples.
Starting the app with no settings at all explains what is missing and offers the same sample mode.

## Run it with the backend

1. Copy `.env.example` to `.env` and fill it in. Git ignores `.env`; keep real keys out of every other file.
2. Start the backend. It needs Redis and its own Google Distance Matrix key.
3. Run the app:

```sh
flutter run --dart-define-from-file=.env
```

| Setting | What it is |
| :-- | :-- |
| `BACKEND_URL` | `http://10.0.2.2:8080` for the Android emulator, `http://localhost:8080` for the iPhone simulator, or your computer's address for a real phone |
| `GOOGLE_MAPS_API_KEY` | Maps SDK for Android and iOS. The build passes it to both platforms; there is nothing to edit in the Android or iOS folders |
| `GOOGLE_PLACES_API_KEY` | Places API, for search. Optional if the Maps key also allows Places |
| `USE_MOCK` | `true` for sample data |

Search uses Google's older Places web service, so "Places API" (not "Places API (New)") has to be enabled for the key.
A blank map with only the Google logo means Google rejected the Maps key.

## How it fits together

| Folder | What is there |
| :-- | :-- |
| `lib/config.dart` | Settings, and which ones are missing |
| `lib/model/` | Rides, sorting, cheapest and fastest |
| `lib/services/` | Backend, place search, location, opening provider apps, sample data |
| `lib/controller/` | The current trip and its fares |
| `lib/view/` | Screens |

The app posts to `/api/v1/compare`:

```json
{ "fromLat": 12.9716, "fromLon": 77.5946, "toLat": 13.0475, "toLon": 77.6067 }
```

## Checks and pictures

```sh
flutter analyze
flutter test
flutter test tool/screenshots.dart --update-goldens   # every screen and state, into tool/screenshots/
```

Product facts are in `PRODUCT.md`, the look in `DESIGN.md`.
