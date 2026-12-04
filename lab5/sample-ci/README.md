# Aplikacja do ćwiczeń CI

Przykładowy menedżer produktów z backendem .NET i frontendem JavaScript. Projekt zawiera testy jednostkowe dla obu części. Workflow'y GitHub Actions z katalogu `.github/workflows` budują i testują aplikację.

## Wymagania lokalne

- .NET 8 SDK
- Node.js 24
- Terminal Linux lub macOS (także WSL)

## Testy backendu

```bash
dotnet test lab5/sample-ci/backend/ProductApi.Tests/ProductApi.Tests.csproj
```

## Testy frontendu

```bash
cd lab5/sample-ci/frontend
npm ci
npm test
npm run build
```

Workflow startowy `CI` buduje i testuje aplikację. W [Lab 5](../lab5.md) przygotujesz zoptymalizowany workflow z niezależnymi zadaniami dla backendu i frontendu, artefaktami oraz kontrolą pull requestu.
