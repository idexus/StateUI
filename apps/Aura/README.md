# Aura

Aura is a seven-day weather forecast written in Swift. The same screen runs on
AppKit, UIKit, Android, WinUI, GTK and Web. From the StateUI repository, run
one of the following commands.

```sh
stateui run --project apps/Aura --host web --configuration release
stateui run --project apps/Aura --host appkit
stateui repo test --suite aura
```

## Try it

Aura requests Warsaw on launch. Enter at least two characters to look up
another city, then select a result or use the arrow keys and Return. Escape
closes search. The header stays above the forecast as it scrolls. A request
failure shows a retry button. The app keeps the temperature unit across
launches. Forecasts and city search require a connection.

Select another day while the temperature curve is moving. The curve, its fill
and the markers change together. Play compares the same local hours across
the week. Moving the hour window or selecting a day stops playback.

## Read the code

- [MainPage](Sources/MainPage.swift) selects six or eight hours at 640 points
  and moves the weekly card beside the chart at 910. The search field and
  scroll view keep their identity.
- [WeatherDesk](Sources/WeatherDesk.swift) handles online requests, cancels
  superseded work and delays a city lookup for 300 ms after the last edit.
- [TemperaturePlot](Sources/TemperaturePlot.swift) projects a fixed number of
  moving temperatures into the current canvas size. [Landscape](Sources/Landscape.swift)
  and [WeekCard](Sources/WeekCard.swift) draw at their allocated sizes.
- [Tests](Tests) supply synthetic HTTP replies and advance the chart with a
  test clock. Playback advances one day immediately and six more at 1.85 s
  intervals. Tests also check the 15-minute refresh boundary without waiting
  for real time. The test target owns all fixture data.

[Open-Meteo](https://open-meteo.com/) provides weather forecasts and city
search. City data comes from [GeoNames](https://www.geonames.org/).
The data is licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
Aura rounds temperatures and converts Celsius to Fahrenheit when requested.
Before deploying a copy, check [Open-Meteo’s API terms](https://open-meteo.com/en/terms)
and [usage limits](https://open-meteo.com/en/pricing).
Aura sends city queries to the Open-Meteo geocoding service and coordinates
to its forecast service.
