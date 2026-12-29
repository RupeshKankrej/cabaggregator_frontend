# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Users
Someone in an Indian city about to take a cab, auto or bike taxi, who wants to know which provider is cheapest or quickest for the trip in front of them before opening any one provider's app.

## Product Purpose
Compare fares from several ride providers (Ola, Uber, Rapido) for one route in one list, then open the chosen provider's app with the trip filled in. Success: the cheapest and the fastest ride are obvious at a glance.

## Positioning
One route, every provider side by side, and a direct hand-off to the provider's own app. The app does not take bookings or payments.

## Capabilities and Constraints
- Flutter app for iPhone and Android phones and tablets. The backend is a separate Spring Boot service (`cabaggregator`).
- Features that must stay: place search, picking a point on the map, fare comparison, opening the chosen provider's app.
- Fares are estimates. Today the backend's three "providers" are its own mock endpoints: price is a formula on road distance, not a quote from Ola, Uber or Rapido. The app must not present them as real quotes.
- Must also run with sample data, no keys and no server. Sample fares are labelled as samples.
- Fares are in rupees. Place search is limited to India.
- New dependencies and backend changes need the owner's approval.

## Brand Commitments
- Name: Cab Aggregator. Look and colours are open.
- Providers are referred to by name; their logos are not copied.

## Product Principles
1. The answer first: cheapest and fastest before anything else.
2. Never pass an estimate or a sample off as a real fare.
3. When something fails, say what happened in plain words and offer the next step.
4. Refreshes are visible; prices never change silently.

## Accessibility & Inclusion
Light and dark follow the system. Good contrast, screen reader labels and large text support, on phones and tablets. Cheapest and fastest are never shown by colour alone.
