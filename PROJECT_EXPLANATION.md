# Lab06 — Weather App: Full Project Explanation

---

## Table of Contents

1. [Project Structure](#1-project-structure)
2. [Architecture Overview](#2-architecture-overview)
3. [Technology: URLSession](#3-technology-urlsession)
4. [Technology: DispatchQueue and Thread Management](#4-technology-dispatchqueue-and-thread-management)
5. [Technology: NSCache and Image Caching](#5-technology-nscache-and-image-caching)
6. [Technology: Combine / @Published / ObservableObject](#6-technology-combine--published--observableobject)
7. [Technology: Swift Codable and JSON Decoding](#7-technology-swift-codable-and-json-decoding)
8. [The OpenWeatherMap API — Data Format](#8-the-openweathermap-api--data-format)
9. [File-by-File Breakdown](#9-file-by-file-breakdown)
   - [lab06App.swift](#lab06appswift)
   - [Model/WeatherData.swift](#modelweatherdataswift)
   - [Services/WeatherService.swift](#servicesweatherserviceswift)
   - [Services/OpenWeatherService.swift](#servicesopenweatherserviceswift)
   - [ViewModels/WeatherViewModel.swift](#viewmodelsweatherviewmodelswift)
   - [Views/WeatherSearchView.swift](#viewsweathersearchviewswift)
   - [Views/WeatherDetailView.swift](#viewsweatherdetailviewswift)
   - [Views/Components/WeatherDayRow.swift](#viewscomponentsweatherdayrowswift)
   - [Views/Components/CachedAsyncImage.swift](#viewscomponentscachedasyncimageswift)
   - [Utilities/ImageCache.swift](#utilitiesimagecacheswift)
   - [Resources/en.lproj/Localizable.strings](#resourcesenlprojlocalizablestrings)
10. [Full Data Flow](#10-full-data-flow)

---

## 1. Project Structure

```
lab06/
├── lab06App.swift                        ← App entry point (@main)
├── Model/
│   └── WeatherData.swift                 ← Domain model + Codable API structs
├── Services/
│   ├── WeatherService.swift              ← Protocol contract + error enum
│   └── OpenWeatherService.swift          ← URLSession implementation
├── ViewModels/
│   └── WeatherViewModel.swift            ← State holder (ObservableObject)
├── Views/
│   ├── WeatherSearchView.swift           ← Search + list screen
│   ├── WeatherDetailView.swift           ← Day detail screen
│   └── Components/
│       ├── WeatherDayRow.swift           ← List row for one day
│       └── CachedAsyncImage.swift        ← Image view with cache support
├── Utilities/
│   └── ImageCache.swift                  ← In-memory image cache (NSCache)
└── Resources/
    ├── en.lproj/Localizable.strings
    ├── pl.lproj/Localizable.strings
    └── uk.lproj/Localizable.strings
```

The project uses the **MVVM** (Model–View–ViewModel) pattern. The View reads
state from the ViewModel, the ViewModel drives the Service, and the Service
talks to the network. Nothing in the View layer touches the network directly.

---

## 2. Architecture Overview

```
User types city name
       │
       ▼
WeatherSearchView        ← SwiftUI View, reads ViewModel via @EnvironmentObject
       │  calls searchWeather(for:)
       ▼
WeatherViewModel         ← ObservableObject, owns @Published state
       │  calls service.fetchForecast(for:completion:)
       ▼
OpenWeatherService       ← Concrete class conforming to WeatherService protocol
       │  URLSession.shared.dataTask(...)
       ▼
OpenWeatherMap REST API  ← Returns JSON over HTTPS
       │
       ▼  (background thread)
JSONDecoder → groupByDay()
       │
       ▼  DispatchQueue.main.async
WeatherViewModel         ← @Published properties updated → SwiftUI re-renders
```

The `WeatherService` protocol is the boundary between the ViewModel and the
network. The ViewModel holds a `WeatherService` reference — not a concrete
`OpenWeatherService`. This enables dependency injection: in tests you swap in a
mock without changing ViewModel code.

---

## 3. Technology: URLSession

`URLSession` is Apple's built-in HTTP/HTTPS client. It handles the entire
lifecycle of a network request: DNS resolution, TLS handshake, sending the
request, receiving response headers, streaming body data, and calling your
completion handler.

### The shared session

```swift
URLSession.shared.dataTask(with: url) { data, response, error in
    // ...
}.resume()
```

`URLSession.shared` is a process-wide singleton with sensible defaults
(connection pooling, cookie storage, caching headers). For most read-only API
calls it is the right choice. If you needed background downloads that survive
app suspension you would create a custom `URLSession(configuration:
.background(withIdentifier:))` instead.

### dataTask vs other task types

| Task type | Purpose |
|---|---|
| `dataTask` | Fetch data fully into memory — used here |
| `downloadTask` | Write response body to a temp file (large files) |
| `uploadTask` | POST/PUT a body from a file or stream |
| `webSocketTask` | Full-duplex WebSocket connection |

### Why you must call `.resume()`

A newly created task starts in the **suspended** state. Calling `.resume()`
moves it to **running**. Forgetting `.resume()` is one of the most common
URLSession bugs — the code compiles fine, the completion handler is simply
never called.

```swift
// Wrong — task is created but never starts
URLSession.shared.dataTask(with: url) { _, _, _ in }

// Correct
URLSession.shared.dataTask(with: url) { _, _, _ in
    // ...
}.resume()
```

### URLComponents — safe URL construction

Rather than building a URL string with string interpolation (which can break on
spaces or special characters), `URLComponents` + `URLQueryItem` handles
percent-encoding automatically:

```swift
var components = URLComponents(string: "https://api.openweathermap.org/data/2.5/forecast")
components?.queryItems = [
    URLQueryItem(name: "q",     value: "New York"),   // encoded to "New%20York"
    URLQueryItem(name: "appid", value: apiKey),
    URLQueryItem(name: "cnt",   value: "40"),
    URLQueryItem(name: "units", value: "metric"),
]
let url = components?.url  // Optional<URL>
```

### The completion handler parameters

```swift
URLSession.shared.dataTask(with: url) { data, response, error in
    // data     — Data?        : the raw response body bytes
    // response — URLResponse? : always cast to HTTPURLResponse for status code
    // error    — Error?       : transport-layer error (no network, TLS fail, etc.)
}
```

`error` is non-nil only for transport failures (no connection, timeout, TLS
error). A server returning 404 or 500 is **not** an error here — it arrives
as a valid `HTTPURLResponse` with that status code. That is why the code checks
both:

```swift
if error != nil {
    // Transport failed (no internet, DNS failure, etc.)
    completion(.failure(.networkUnavailable))
    return
}

guard (200..<300).contains(httpResponse.statusCode) else {
    // Server replied but with an error status
    let failure: WeatherServiceError = httpResponse.statusCode == 404
        ? .invalidCity
        : .invalidResponse
    completion(.failure(failure))
    return
}
```

---

## 4. Technology: DispatchQueue and Thread Management

### Why this matters with URLSession

`URLSession` completion handlers run on an **internal background thread** —
not the main thread. SwiftUI views and their `@Published` state must be read
and written on the **main thread**. Updating a `@Published` property from a
background thread causes undefined behaviour (race conditions, crashes, UI
freezes).

The fix is `DispatchQueue.main.async`, which enqueues a closure to run on the
main run loop, usually within one frame:

```swift
URLSession.shared.dataTask(with: url) { data, response, error in
    // ← This closure runs on URLSession's background thread

    guard let data = data else {
        DispatchQueue.main.async {
            completion(.failure(.decodingError))   // ← Now on main thread
        }
        return
    }

    do {
        let decoded = try JSONDecoder().decode(WeatherAPIResponse.self, from: data)
        let forecasts = Self.groupByDay(decoded)    // ← Still background thread
        DispatchQueue.main.async {
            completion(.success(forecasts))          // ← Hop to main thread
        }
    } catch {
        DispatchQueue.main.async { completion(.failure(.decodingError)) }
    }
}.resume()
```

The JSON decoding (`JSONDecoder().decode(...)`) and the day-grouping logic
happen on the background thread intentionally — that is where they should run,
since both are CPU work that would block the UI if done on the main thread.
Only after the result is ready does the code hop back to main.

### The main thread rule in SwiftUI

The project build setting `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` enforces
that all types without an explicit actor annotation are implicitly bound to the
main actor. This means `WeatherViewModel` is `@MainActor`. The
`DispatchQueue.main.async` calls ensure the completion block respects this
isolation even though the callback originates on a background thread from
URLSession.

### weak self in closures

```swift
service.fetchForecast(for: trimmed) { [weak self] result in
    guard let self = self else { return }
    self.isLoading = false
    // ...
}
```

The `[weak self]` capture prevents a **retain cycle**. Without it:
- The ViewModel holds a strong reference to `service`
- The service's completion closure holds a strong reference back to the ViewModel
- Neither can be deallocated

With `[weak self]`, the ViewModel can be released and the closure simply exits
early via the `guard`.

---

## 5. Technology: NSCache and Image Caching

### The problem

Weather icons are small PNG images served from
`https://openweathermap.org/img/wn/{iconCode}@2x.png`. Every time a `List`
row scrolls on screen and `CachedAsyncImage.onAppear` fires, we do not want to
hit the network again for an image we already downloaded. That is what
`ImageCache` solves.

### NSCache

`NSCache` is an in-memory key-value store built into Foundation. It differs
from a plain `Dictionary` in two important ways:

1. **Automatic eviction** — under memory pressure iOS can silently discard
   cached objects. Your code never crashes; you simply get a cache miss and
   re-download.
2. **Thread-safe** — `NSCache` is safe to read/write from multiple threads
   simultaneously without external locking. A `Dictionary` would require a
   lock or a serial dispatch queue.

```swift
private let cache = NSCache<NSString, UIImage>()
```

The generic types `<KeyType, ObjectType>` must be Objective-C compatible
(`NSObject` subclasses or bridged types). That is why the key is `NSString`
instead of `String`, and the value is `UIImage` (which inherits from
`NSObject`).

### countLimit

```swift
cache.countLimit = 100
```

Caps the cache at 100 images. When the 101st image is inserted, `NSCache`
automatically evicts the least-recently-used entry. Without a limit the cache
grows until the system kills the app for using too much memory.

### The singleton pattern

```swift
final class ImageCache {
    static let shared = ImageCache()
    private init() { ... }
}
```

`static let` in Swift is lazily initialized and thread-safe (guaranteed by the
language runtime). The `private init()` prevents any other part of the code
from creating a second instance. This ensures only one cache exists — if you
created multiple caches, each would have its own NSCache and the benefits of
sharing across views would be lost.

### The cache lookup pattern

```swift
func loadImage(from urlString: String, completion: @escaping (UIImage?) -> Void) {
    let key = urlString as NSString

    // 1. Cache hit — return immediately, synchronously, no network
    if let cached = cache.object(forKey: key) {
        completion(cached)
        return
    }

    // 2. Cache miss — fetch from network
    guard let url = URL(string: urlString) else {
        completion(nil)
        return
    }

    URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
        guard let data = data, let image = UIImage(data: data) else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        // 3. Store in cache before calling back
        self?.cache.setObject(image, forKey: key)
        DispatchQueue.main.async { completion(image) }
    }.resume()
}
```

On a cache hit the completion is called synchronously (before the function
even returns). On a cache miss the network fires on a background thread, and
`DispatchQueue.main.async` ensures the completion is always delivered on the
main thread regardless of path.

### Why UIImage instead of SwiftUI's Image

`NSCache` requires `NSObject` subclasses as its value type. `UIImage` is an
`NSObject`. SwiftUI's `Image` is a value type (struct) and cannot be stored in
`NSCache` directly. The bridge is done in `CachedAsyncImage`:

```swift
Image(uiImage: image)   // converts UIImage → SwiftUI Image for display
```

---

## 6. Technology: Combine / @Published / ObservableObject

The `WeatherViewModel` uses Combine's `@Published` property wrapper and the
`ObservableObject` protocol to drive SwiftUI re-renders automatically.

### How ObservableObject works

When a class conforms to `ObservableObject`, the Swift compiler synthesises an
`objectWillChange` publisher (type `ObservableObjectPublisher`). Every
`@Published` property automatically calls `objectWillChange.send()` just
before its value changes. SwiftUI subscriptions on `@StateObject` /
`@ObservedObject` / `@EnvironmentObject` receive that signal and schedule a
view re-render.

```swift
final class WeatherViewModel: ObservableObject {
    @Published var forecasts: [DayForecast] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var cityName: String?
}
```

Setting `self.isLoading = true` automatically triggers a SwiftUI redraw that
shows the `ProgressView`. Setting `self.forecasts = result` triggers a redraw
that shows the list. No manual notification code is needed.

### internal import Combine

```swift
internal import Combine
```

Swift 5.9 module visibility modifiers. `internal import` means the Combine
framework is available inside this file but its types are not re-exported to
other modules that import `WeatherViewModel`. Since `@Published` is backed by
Combine, the import is required. Using `internal` (vs the default `public`)
prevents accidental leakage of Combine types across module boundaries.

### @StateObject vs @EnvironmentObject

In `lab06App.swift`:

```swift
@StateObject private var viewModel = WeatherViewModel(service: OpenWeatherService())
```

`@StateObject` creates the ViewModel once and keeps it alive for the entire
lifetime of the owning view (the App struct here). If the App struct is
recreated (e.g. during live previews), SwiftUI reuses the existing instance
instead of creating a new one — preventing a re-fetch on every render.

```swift
.environmentObject(viewModel)
```

This injects the ViewModel into the SwiftUI environment so any descendant view
can access it without being passed it explicitly as a parameter.

In `WeatherSearchView`:

```swift
@EnvironmentObject var viewModel: WeatherViewModel
```

This reads the ViewModel from the environment. The view subscribes to its
`objectWillChange` publisher automatically and re-renders whenever any
`@Published` property changes.

---

## 7. Technology: Swift Codable and JSON Decoding

### The Codable protocol

`Codable` is a type alias for `Encodable & Decodable`. Any struct or class
conforming to `Codable` can be serialised to/from JSON, plist, or any other
format an `Encoder`/`Decoder` supports.

For structs where Swift property names exactly match the JSON keys, conformance
is entirely compiler-synthesised — no code needed:

```swift
struct ForecastWeather: Codable {
    let description: String
    let icon: String
}
```

The JSON field `"description"` maps to `description`, `"icon"` maps to `icon`.
Done.

### CodingKeys for renamed fields

The OpenWeatherMap API uses `snake_case` keys (`temp_min`, `feels_like`) while
Swift convention is `camelCase`. The `CodingKeys` enum remaps them:

```swift
struct ForecastMain: Codable {
    let temp: Double
    let tempMin: Double    // Swift name
    let tempMax: Double
    let feelsLike: Double
    let pressure: Int
    let humidity: Int

    enum CodingKeys: String, CodingKey {
        case temp
        case tempMin   = "temp_min"    // JSON key → Swift property
        case tempMax   = "temp_max"
        case feelsLike = "feels_like"
        case pressure
        case humidity
    }
}
```

When you define `CodingKeys`, you must list **all** properties, even the ones
whose names match the JSON key (like `temp`, `pressure`, `humidity`). If you
omit a property from `CodingKeys`, the decoder will throw a "key not found"
error.

### JSONDecoder

```swift
let decoded = try JSONDecoder().decode(WeatherAPIResponse.self, from: data)
```

`JSONDecoder` parses the raw `Data` bytes (the HTTP response body) into the
Codable type tree. `decode(_:from:)` is a throwing function — if the JSON is
malformed or a required key is missing, it throws a `DecodingError` which is
caught and mapped to `.decodingError`.

---

## 8. The OpenWeatherMap API — Data Format

**Endpoint used:**
```
GET https://api.openweathermap.org/data/2.5/forecast
    ?q=London
    &appid={key}
    &cnt=40
    &units=metric
```

- `q` — city name (free text, the API attempts fuzzy matching)
- `appid` — API key for authentication
- `cnt` — number of 3-hour time slots to return (max 40 = ~5 days)
- `units=metric` — temperatures in °C, wind in m/s

### Raw JSON structure

```json
{
  "cod": "200",
  "list": [
    {
      "dt": 1748995200,
      "main": {
        "temp": 18.4,
        "feels_like": 17.9,
        "temp_min": 18.4,
        "temp_max": 19.1,
        "pressure": 1015,
        "humidity": 72
      },
      "weather": [
        {
          "id": 803,
          "main": "Clouds",
          "description": "broken clouds",
          "icon": "04d"
        }
      ],
      "wind": {
        "speed": 4.12,
        "deg": 250
      }
    },
    ...39 more items at 3-hour intervals...
  ],
  "city": {
    "id": 2643743,
    "name": "London",
    "country": "GB",
    "sunrise": 1748928300,
    "sunset":  1748985000
  }
}
```

### Key field explanations

| Field | Type | Meaning |
|---|---|---|
| `dt` | Unix timestamp (seconds) | The start of this 3-hour slot |
| `main.temp` | Double | Current temperature for this slot |
| `main.temp_min` / `temp_max` | Double | Min/max within this 3-hour slot |
| `main.feels_like` | Double | Apparent temperature |
| `main.pressure` | Int | Atmospheric pressure in hPa |
| `main.humidity` | Int | Relative humidity % |
| `weather[0].icon` | String | Icon code e.g. `"04d"` |
| `weather[0].description` | String | Human description e.g. `"broken clouds"` |
| `wind.speed` | Double | Wind speed in m/s (because `units=metric`) |
| `wind.deg` | Int | Wind direction in degrees (0–360, 0 = North) |
| `city.sunrise` / `sunset` | Unix timestamp | Same for all slots; city-level |

### Icon URL

```
https://openweathermap.org/img/wn/{iconCode}@2x.png
```

Example: icon code `04d` → `https://openweathermap.org/img/wn/04d@2x.png`

The suffix `d` = day, `n` = night. The `@2x` requests a 100×100 Retina image
instead of the default 50×50.

### The grouping problem — 3-hour slots → daily forecasts

The API returns up to 40 slots spaced 3 hours apart, not one-per-day. The app
must collapse these into daily summaries:

```swift
private static func groupByDay(_ response: WeatherAPIResponse) -> [DayForecast] {
    let calendar = Calendar.current

    // Convert city-level sunrise/sunset timestamps once
    let sunrise = response.city.sunrise > 0
        ? Date(timeIntervalSince1970: response.city.sunrise) : nil
    let sunset  = response.city.sunset  > 0
        ? Date(timeIntervalSince1970: response.city.sunset)  : nil

    // Build a dictionary: start-of-day → [all slots for that day]
    var groups: [Date: [ForecastListItem]] = [:]
    for item in response.list {
        let day = calendar.startOfDay(for: Date(timeIntervalSince1970: item.dt))
        groups[day, default: []].append(item)
    }

    return groups.map { day, items in
        // Pick the slot closest to noon (12:00) as the representative reading
        // 43200 seconds = 12 hours
        let noonTimestamp = day.timeIntervalSince1970 + 43_200
        let representative = items.min(by: {
            abs($0.dt - noonTimestamp) < abs($1.dt - noonTimestamp)
        }) ?? items[0]

        return DayForecast(
            date:        day,
            // Real daily min/max: scan ALL slots for the day
            tempMin:     items.map(\.main.tempMin).min() ?? representative.main.temp,
            tempMax:     items.map(\.main.tempMax).max() ?? representative.main.temp,
            // Point-in-time readings from the noon slot
            feelsLike:   representative.main.feelsLike,
            pressure:    representative.main.pressure,
            humidity:    representative.main.humidity,
            windSpeed:   representative.wind.speed,
            windDeg:     representative.wind.deg,
            description: representative.weather.first?.description ?? "",
            iconCode:    representative.weather.first?.icon ?? "01d",
            // City-level, same for all days
            sunrise:     sunrise,
            sunset:      sunset
        )
    }
    .sorted { $0.date < $1.date }
}
```

**Why noon?** The noon slot gives the most representative weather for a day.
Using midnight would show night conditions; using the first slot could be
3 AM. Weather apps conventionally show midday conditions as the daily summary.

**Why scan all slots for min/max?** `temp_min` and `temp_max` in each 3-hour
slot are the extremes for that 3-hour window, not the day. Taking the global
min and max across all slots gives the true daily range.

**`calendar.startOfDay`** strips the time component and returns midnight in the
device's current time zone. This correctly groups slots that straddle midnight
even when the user's time zone differs from the server's UTC timestamps.

---

## 9. File-by-File Breakdown

---

### lab06App.swift

```swift
@main
struct lab06App: App {
    @StateObject private var viewModel = WeatherViewModel(service: OpenWeatherService())

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                WeatherSearchView()
            }
            .environmentObject(viewModel)
        }
    }
}
```

**`@main`** — marks this struct as the process entry point. The Swift compiler
generates the `main()` function that iOS calls when the app launches. Only one
`@main` is allowed per target (the deleted `WeatherApp/AppDelegate.swift` had
a conflicting `@main`, which would have prevented compilation).

**`@StateObject`** — creates the `WeatherViewModel` exactly once. Unlike
`@ObservedObject`, `@StateObject` is owned by this view; the object is not
recreated if the view struct is recreated (which SwiftUI does often during
layout passes).

**Dependency injection** — `WeatherViewModel(service: OpenWeatherService())`
passes the concrete service through the protocol type. The ViewModel stores
`private let service: WeatherService` — it knows nothing about
`OpenWeatherService`. This decouples the two and makes the ViewModel testable
with a mock service.

**`NavigationStack`** — the modern SwiftUI navigation container (iOS 16+).
It manages a stack of views and supports type-safe `navigationDestination`
registrations.

**`.environmentObject(viewModel)`** — injects the ViewModel into the SwiftUI
environment tree so every descendant view can access it with
`@EnvironmentObject` without explicit passing.

---

### Model/WeatherData.swift

This file contains two distinct layers:

**Layer 1 — Domain model** (`DayForecast`): what the Views know about.
**Layer 2 — API models** (`WeatherAPIResponse` and friends): what JSON decodes into.

```swift
struct DayForecast: Identifiable {
    let id = UUID()
    let date: Date
    let tempMin: Double
    let tempMax: Double
    // ...
}
```

`DayForecast` is **not** `Codable`. It is the clean internal representation
that the app works with. It is insulated from API changes — if OpenWeatherMap
renames a JSON key, only the Codable structs change, not `DayForecast`.

`Identifiable` (via `let id = UUID()`) allows SwiftUI's `ForEach` to track
rows uniquely without an explicit `id:` parameter, and allows
`NavigationLink(value: forecast.id)` to work.

```swift
struct WeatherAPIResponse: Codable {
    let list: [ForecastListItem]
    let city: ForecastCity
}
```

`WeatherAPIResponse` maps 1:1 to the top-level JSON object. Only the fields
the app actually uses are declared — `JSONDecoder` ignores any JSON keys that
have no matching Swift property (no error thrown for extra keys).

```swift
struct ForecastMain: Codable {
    let temp: Double
    let tempMin: Double
    let tempMax: Double
    let feelsLike: Double
    let pressure: Int
    let humidity: Int

    enum CodingKeys: String, CodingKey {
        case temp
        case tempMin   = "temp_min"
        case tempMax   = "temp_max"
        case feelsLike = "feels_like"
        case pressure
        case humidity
    }
}
```

The `CodingKeys` enum is only needed when the Swift name differs from the JSON
key. The `case temp` entries that match identically are still required — if any
key is missing from `CodingKeys`, the decoder cannot synthesise the mapping
for the others.

`ForecastCity` stores `sunrise` and `sunset` as `TimeInterval` (Double,
seconds since 1970-01-01 UTC) matching the raw JSON. Conversion to `Date`
happens in `OpenWeatherService.groupByDay` at the use site.

---

### Services/WeatherService.swift

```swift
enum WeatherServiceError: Error, LocalizedError {
    case invalidCity
    case networkUnavailable
    case invalidResponse
    case apiError(String)
    case decodingError

    var errorDescription: String? {
        switch self {
        case .invalidCity:
            return NSLocalizedString("error_invalid_city", comment: "")
        // ...
        }
    }
}

protocol WeatherService {
    func fetchForecast(for city: String,
                       completion: @escaping (Result<[DayForecast], WeatherServiceError>) -> Void)
}
```

**`LocalizedError`** — extends `Error` with an `errorDescription: String?`
property. When `.localizedDescription` is called on a `WeatherServiceError`,
it returns this string. The ViewModel uses this directly:

```swift
self.errorMessage = error.localizedDescription
```

**`Result<[DayForecast], WeatherServiceError>`** — Swift's standard
result type. `.success` carries the value, `.failure` carries the typed error.
Using a typed error (instead of `Error`) means the caller knows exactly which
errors are possible and the compiler enforces exhaustive handling.

**`@escaping`** — the completion closure is `@escaping` because it is stored
and called later (after the function returns, on a different thread). Without
`@escaping`, Swift would only allow the closure to be called synchronously
before the function returns.

**The protocol** decouples the ViewModel from any specific implementation. The
app uses `OpenWeatherService`, but a test could provide:

```swift
struct MockWeatherService: WeatherService {
    func fetchForecast(for city: String,
                       completion: @escaping (Result<[DayForecast], WeatherServiceError>) -> Void) {
        completion(.success([/* canned data */]))
    }
}
```

---

### Services/OpenWeatherService.swift

This is the networking core. The full flow:

**Step 1 — Build URL**

```swift
var components = URLComponents(string: baseURL)
components?.queryItems = [
    URLQueryItem(name: "q",     value: trimmed),
    URLQueryItem(name: "appid", value: apiKey),
    URLQueryItem(name: "cnt",   value: "40"),
    URLQueryItem(name: "units", value: "metric"),
]
guard let url = components?.url else {
    completion(.failure(.invalidCity))
    return
}
```

`URLComponents` is safe because it percent-encodes query values. A city like
`"São Paulo"` becomes `"S%C3%A3o%20Paulo"` automatically.

**Step 2 — Start the network request**

```swift
URLSession.shared.dataTask(with: url) { data, response, error in
    // ...
}.resume()
```

URLSession creates a task in suspended state. `.resume()` starts it. The
closure is stored by URLSession and invoked on an internal background thread
when the response arrives or an error occurs.

**Step 3 — Error handling**

```swift
if error != nil {
    DispatchQueue.main.async { completion(.failure(.networkUnavailable)) }
    return
}

guard let httpResponse = response as? HTTPURLResponse else {
    DispatchQueue.main.async { completion(.failure(.invalidResponse)) }
    return
}

guard (200..<300).contains(httpResponse.statusCode) else {
    let failure: WeatherServiceError = httpResponse.statusCode == 404
        ? .invalidCity : .invalidResponse
    DispatchQueue.main.async { completion(.failure(failure)) }
    return
}
```

The cast `response as? HTTPURLResponse` is needed because `URLResponse` (the
base type) has no `statusCode`. The HTTP subclass `HTTPURLResponse` adds it.
For any request to an HTTP/HTTPS URL this cast always succeeds.

**Step 4 — Decode**

```swift
let decoded = try JSONDecoder().decode(WeatherAPIResponse.self, from: data)
let forecasts = Self.groupByDay(decoded)
DispatchQueue.main.async { completion(.success(forecasts)) }
```

`JSONDecoder().decode` is synchronous and CPU-bound. It runs here on the
URLSession background thread — the correct place for it — before hopping to
main to deliver the result.

**Step 5 — groupByDay** (see [Section 8](#8-the-openweathermap-api--data-format) for full explanation)

---

### ViewModels/WeatherViewModel.swift

```swift
final class WeatherViewModel: ObservableObject {
    @Published var forecasts: [DayForecast] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var cityName: String?

    private let service: WeatherService

    init(service: WeatherService) {
        self.service = service
    }
```

The ViewModel is declared `final` — it cannot be subclassed. This is a minor
optimisation (the compiler can devirtualise method calls) and also a design
statement that this class is not meant to be extended.

**Validation before network**

```swift
static func validateSearchQuery(_ query: String) -> String? {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty { return NSLocalizedString("validation_empty_search", comment: "") }
    if trimmed.count < 2 { return NSLocalizedString("validation_too_short", comment: "") }
    return nil
}
```

This runs synchronously, with no network involved. It is `static` because it
needs no instance state. Returning `nil` means validation passed.

**Search orchestration**

```swift
func searchWeather(for city: String) {
    if let error = Self.validateSearchQuery(city) {
        self.errorMessage = error   // triggers SwiftUI alert immediately
        return
    }

    isLoading = true    // ← triggers ProgressView
    errorMessage = nil

    service.fetchForecast(for: city.trimmingCharacters(in: .whitespacesAndNewlines)) { [weak self] result in
        guard let self = self else { return }
        self.isLoading = false   // ← hides ProgressView

        switch result {
        case .success(let forecasts):
            self.forecasts = forecasts   // ← rebuilds List
            self.cityName = city
        case .failure(let error):
            self.forecasts = []
            self.errorMessage = error.localizedDescription   // ← triggers alert
        }
    }
}
```

The ViewModel sets `isLoading = true` before the async call and `isLoading = false`
in the completion — regardless of success or failure. This is important: if
you only clear `isLoading` on success, a network failure leaves the spinner
spinning forever.

---

### Views/WeatherSearchView.swift

```swift
struct WeatherSearchView: View {
    @EnvironmentObject var viewModel: WeatherViewModel
    @State private var searchText = ""
    @State private var showError = false
```

`@State` is local-only UI state. `searchText` and `showError` do not need to
live in the ViewModel — they are ephemeral display concerns of this view.

```swift
List {
    ForEach(viewModel.forecasts) { forecast in
        NavigationLink(value: forecast.id) {
            WeatherDayRow(forecast: forecast)
        }
    }
}
```

`NavigationLink(value:)` is the data-driven navigation API (iOS 16+). Instead
of embedding a destination view directly in the link (the old approach), it
stores a value. The actual destination view is declared separately with
`navigationDestination(for:)`:

```swift
.navigationDestination(for: UUID.self) { id in
    if let forecast = viewModel.forecasts.first(where: { $0.id == id }) {
        WeatherDetailView(forecast: forecast)
    }
}
```

This separation means the routing logic can be changed without touching the
list. It also enables programmatic navigation.

```swift
.searchable(
    text: $searchText,
    prompt: Text(NSLocalizedString("search_placeholder", comment: ""))
)
.onSubmit(of: .search) {
    viewModel.searchWeather(for: searchText)
}
```

`.searchable` adds a system-styled search bar to the navigation bar.
`.onSubmit(of: .search)` fires when the user taps the keyboard's Search/Return
key. There is no search-as-you-type here — the API is only called on submit,
preventing a request per keystroke.

```swift
.onChange(of: viewModel.errorMessage) {
    showError = viewModel.errorMessage != nil
}
.alert("Error", isPresented: $showError) {
    Button("OK", role: .cancel) { viewModel.errorMessage = nil }
} message: {
    Text(viewModel.errorMessage ?? "")
}
```

The alert is driven by `showError` (a local `@State` Bool). `onChange` bridges
the ViewModel's string into the Bool the alert needs. When the user taps OK,
`viewModel.errorMessage = nil` clears the ViewModel state so the error cannot
re-trigger.

---

### Views/WeatherDetailView.swift

```swift
private static let titleFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateStyle = .long
    f.timeStyle = .none
    return f
}()
```

`DateFormatter` is expensive to create (it parses locale and calendar data on
init). Declaring it `static` means it is created once per type, not once per
view instance. The `let` with a closure initialiser is a lazy computed
property — it is allocated the first time it is accessed.

The view uses two formatters: `titleFormatter` for the navigation title
(e.g. "Wednesday, May 7, 2026") and `timeFormatter` for sunrise/sunset times
(e.g. "5:43 AM").

```swift
if forecast.sunrise != nil || forecast.sunset != nil {
    GroupBox(label: SectionLabel(icon: "sunrise.fill", ...)) {
        // ...
    }
}
```

The sunrise/sunset `GroupBox` is conditionally shown. `DayForecast.sunrise`
and `sunset` are `Optional<Date>` — they are `nil` if the server returned 0
(some API edge cases). This guard prevents showing an empty section.

`DetailRow` and `SectionLabel` are declared `private struct` at the bottom of
the file. The `private` modifier keeps them invisible outside this file — they
are implementation details of this specific view, not reusable across the app.

---

### Views/Components/WeatherDayRow.swift

```swift
private static let dateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateStyle = .full
    f.timeStyle = .none
    return f
}()
```

`.full` date style produces locale-aware strings like "Wednesday, May 7, 2026"
in English, "Среда, 7 травня 2026 р." in Ukrainian. The formatter uses the
device locale automatically — no extra code needed.

```swift
Text(String(
    format: NSLocalizedString("cell_temp_format", comment: ""),
    forecast.tempMin, forecast.tempMax
))
```

The localized string `"cell_temp_format"` is `"↓ %.1f°C  ↑ %.1f°C"` in
English. `String(format:)` substitutes `%.1f` (float with 1 decimal place)
with the actual values. The arrows and degree symbol are in the strings file,
not in the Swift code — translators can rearrange them if needed.

---

### Views/Components/CachedAsyncImage.swift

```swift
struct CachedAsyncImage: View {
    let url: String
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "cloud.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear {
            ImageCache.shared.loadImage(from: url) { loaded in
                self.image = loaded
            }
        }
    }
}
```

`@State private var image: UIImage?` starts as `nil`. When `onAppear` fires,
`ImageCache.loadImage` is called. On a cache hit, `image` is set synchronously
within the same run-loop turn — the placeholder cloud icon flashes for less
than a frame. On a cache miss, the URLSession download happens on a background
thread and the completion (always dispatched to main) sets `image`, triggering
a SwiftUI re-render that swaps the placeholder for the real icon.

The placeholder is `"cloud.fill"` — an SF Symbol. This is preferable to
leaving empty space because it gives the layout correct dimensions immediately,
preventing the row from jumping height when the image loads.

**Why `onAppear` instead of `task`?** The `loadImage` API uses a completion
closure (not async/await), so `onAppear` (which accepts a synchronous closure)
is the natural fit. Using `.task {}` would require wrapping the callback in a
`withCheckedContinuation`.

---

### Utilities/ImageCache.swift

```swift
final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 100
    }
    // ...
}
```

Full explanation covered in [Section 5](#5-technology-nscache-and-image-caching).

One additional detail: `[weak self]` inside the URLSession closure:

```swift
URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
    guard let data = data, let image = UIImage(data: data) else {
        DispatchQueue.main.async { completion(nil) }
        return
    }
    self?.cache.setObject(image, forKey: key)   // ← weak, could be nil
    DispatchQueue.main.async { completion(image) }
}.resume()
```

If the `ImageCache` singleton is somehow deallocated while a download is in
flight (in practice this cannot happen with a singleton, but it is correct
style), the `self?.cache.setObject` becomes a no-op and the image is simply
not cached. The completion still fires with the image — the user sees it, but
the next request re-downloads it.

---

### Resources/en.lproj/Localizable.strings

```
"app_title"              = "Weather";
"forecast_title_format"  = "Forecast — %@";
"search_placeholder"     = "Enter city name...";
"empty_state"            = "Search for a city to see the 7-day forecast";

"cell_temp_format"       = "↓ %.1f°C  ↑ %.1f°C";
"cell_pressure_format"   = "%d hPa";

"detail_temp_min"        = "Min Temperature";
"detail_temp_max"        = "Max Temperature";
...
```

The app has three locales: **en** (English), **pl** (Polish), **uk**
(Ukrainian). iOS selects the appropriate `.lproj` folder at runtime based on
the device's language setting.

`NSLocalizedString("key", comment: "")` looks up the key in the bundle's
`Localizable.strings` for the current locale. If no match is found, the key
itself is returned as-is (so the app degrades gracefully if a translation is
missing).

`%@` in format strings is a placeholder for an `NSObject` / Swift string.
`%.1f` is a C-style format specifier for a float with 1 decimal. `%d` is for
integers. These format specifiers are evaluated by `String(format:)`, not by
the strings file system — the strings file just stores the template.

The `comment:` parameter is metadata for translators (shown in Xcode's
localization export). It is ignored at runtime.

---

## 10. Full Data Flow

Here is the complete journey from user input to rendered screen:

```
1. User types "London" in the search bar
   └─ @State searchText = "London"

2. User taps the Search key on the keyboard
   └─ .onSubmit(of: .search) fires
   └─ viewModel.searchWeather(for: "London") called on main thread

3. WeatherViewModel.searchWeather
   ├─ validateSearchQuery("London") → nil (passes)
   ├─ isLoading = true          → SwiftUI re-renders → ProgressView shown
   ├─ errorMessage = nil
   └─ service.fetchForecast(for: "London", completion: {...})

4. OpenWeatherService.fetchForecast
   ├─ URLComponents builds:
   │  https://api.openweathermap.org/data/2.5/forecast
   │  ?q=London&appid=...&cnt=40&units=metric
   └─ URLSession.shared.dataTask(with: url) { ... }.resume()
      └─ URLSession dispatches the request on a background thread
         DNS → TCP → TLS → HTTP GET → response streaming

5. ~300ms later — on URLSession background thread:
   ├─ error == nil  ✓
   ├─ httpResponse.statusCode == 200  ✓
   ├─ data contains ~15 KB of JSON
   ├─ JSONDecoder().decode(WeatherAPIResponse.self, from: data)
   │  └─ Parses ~40 ForecastListItem structs
   └─ groupByDay(decoded)
      ├─ calendar.startOfDay groups items by midnight
      ├─ Finds noon-closest slot per day (representative)
      ├─ Scans all slots for true daily min/max
      └─ Returns [DayForecast] sorted oldest-first

6. DispatchQueue.main.async { completion(.success(forecasts)) }
   └─ Hops back to main thread

7. WeatherViewModel completion handler (on main thread):
   ├─ isLoading = false         → ProgressView hidden
   ├─ forecasts = [5 DayForecast values]  → List rebuilt
   └─ cityName = "London"       → Navigation title updates

8. SwiftUI re-renders WeatherSearchView:
   └─ List shows 5 rows via ForEach(viewModel.forecasts)
      └─ Each row: WeatherDayRow(forecast:)

9. For each visible WeatherDayRow:
   └─ CachedAsyncImage.onAppear fires
      ├─ ImageCache.shared.loadImage(from: "...04d@2x.png")
      │
      ├─ CACHE HIT:  image = cachedUIImage → row renders immediately
      │
      └─ CACHE MISS:
         └─ URLSession.shared.dataTask(with: iconURL) { ... }.resume()
            └─ ~100ms later — background thread:
               ├─ UIImage(data: data) decoded
               ├─ cache.setObject(image, forKey: urlString)
               └─ DispatchQueue.main.async { self.image = loaded }
                  └─ @State image changes → SwiftUI swaps cloud placeholder
                     for real weather icon

10. User taps a row:
    └─ NavigationLink(value: forecast.id) pushes UUID onto NavigationStack
    └─ .navigationDestination(for: UUID.self) matches
    └─ WeatherDetailView(forecast: matchedForecast) pushed
       └─ Shows GroupBox sections for temperature, conditions, sunrise/sunset
       └─ CachedAsyncImage at 100×100 — likely a cache hit from step 9
```