# Design: the usual, done well

A familiar ride-comparison screen, chosen on purpose over louder directions. Quality bar: Uber (plain, big clear type), Google Flights (calm comparison), Bridge (same family). Colours live in `lib/theme.dart`.

## Rules

- **The answer first.** Two tiles, Cheapest and Fastest pickup, hold the largest type on the screen. Tapping one also sorts the list that way.
- **Two colours with fixed meanings.** Green is the cheapest fare. Blue is the fastest pickup, and anything you can tap. Both are always said in words as well.
- **Cards on a slightly darker ground.** No shadows except on things floating over the map. Corners: 14 for cards, 12 for buttons and fields.
- **The platform's own typeface**, figures aligned in columns. Fares 21 bold in the list, 34 bold in the tiles.
- **One main button per screen**, naming the next step: Choose pickup, Choose drop-off, Compare fares.
- **Providers by name**, never by logo or brand colour. The icon shows the kind of vehicle.
- **Nothing changes silently.** Fares show when they were checked and only change after Refresh. A failed refresh keeps the old fares and says so.
- **Samples and estimates are labelled** wherever fares are shown.

## Sizes

- From 840 wide, the trip and its fares sit side by side. Below that, fares get their own page. Once fares show side by side, Compare and the car make way for Refresh.
- Above about 1.4 times text size, tiles and fares stack instead of sitting side by side.
- The home car animation stands still when the system asks for less motion.
