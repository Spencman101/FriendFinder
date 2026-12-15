# FriendFinder

FriendFinder is a Flutter app backed by Firebase. Event discovery uses the
AllEvents API from Firebase Cloud Functions so the API key is never sent to the
mobile app.

## AllEvents setup

The Functions code uses Node.js 22. For local emulation:

1. Copy `functions/.env.example` to `functions/.env` and set `AE_API_KEY` there.
2. Install and run the Functions emulator:

   ```powershell
   cd functions
   npm install
   npm run build
   cd ..
   firebase emulators:start --only functions
   ```

Deploying Cloud Functions requires the Firebase project to use the Blaze
plan; the emulator can be used without deploying.

For deployment, set the key as a Firebase Functions secret and deploy:

```powershell
firebase functions:secrets:set AE_API_KEY
firebase deploy --only functions
```

The Functions expose three callable operations:

- `suggestCities` uses `/v1/geo/city_suggestion` to resolve the city's exact
  state and country.
- `listCityEvents` uses `/v1/events/list_es` with `reqRows=10`, zero-based
  `page`, `cached=true`, and optional category-slug interests.
- `getEventDetails` uses `/v1/get_event` when an event card is opened.

AllEvents responses are cached by the API by default. The Flutter repository
also keeps successful responses in memory for the documented cache window.
Event IDs remain strings; event display uses the venue-local `display` value,
while Unix timestamps remain available for UTC comparisons.

## Smoke test

Load the key from `functions/.env` into the PowerShell environment, then call
the documented city-list endpoint directly:

```powershell
$env:AE_API_KEY = (Get-Content functions\.env | Where-Object { $_ -match '^AE_API_KEY=' } | Select-Object -First 1) -replace '^AE_API_KEY=', ''
curl.exe -G "https://developer.allevents.in/v1/events/list_es" `
  --data-urlencode "city=Austin" `
  --data-urlencode "state=TX" `
  --data-urlencode "country=United States" `
  --data-urlencode "reqRows=10" `
  --data-urlencode "cached=true" `
  -H "X-API-Key: $env:AE_API_KEY"
```

The key is never included in the URL or in app code. The function reports
AllEvents `code` values (such as `invalid_key`, `credits_exhausted`, and
`endpoint_not_allowed`) in its error details. HTTP 429 responses honor
`Retry-After`; temporary 5xx responses retry with backoff.

## Tests

```powershell
cd functions
npm test
npm run build
```

The API client tests use mocked HTTP responses and do not consume API credits.
