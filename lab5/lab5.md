# Laboratorium 5 — CI w GitHub Actions

**5 grudnia 2026 · 90 minut**

Przebudujesz workflow budujący i testujący aplikację. Na swoim pull requeście pokażesz, jak CI wykrywa nieudaną asercję i potwierdza poprawkę.

## 1. Uruchom bazowy workflow

Otwórz terminal używany na Lab 2. Polecenia możesz wykonać w terminalu Linux/macOS albo PowerShell. Jeśli masz już repozytorium, przejdź do jego katalogu, zapisz ewentualne zmiany z poprzedniego laboratorium i zacznij od `git switch main`.

```bash
git clone https://github.com/robert-cialowicz-ideispl/wsei-devops-lab-z26ns.git
cd wsei-devops-lab-z26ns
git switch main
git pull --ff-only
git switch -c lab5/twoj-login
```

Zastąp `twoj-login` swoim loginem GitHub. Pracuj na własnej gałęzi. Testy wykonają się na runnerach GitHub.

1. Otwórz [`.github/workflows/ci.yml`](../.github/workflows/ci.yml). Znajdź zdarzenia w `on`, zależności `needs` oraz kroki publikujące artefakty.
2. W `run-name` zmień początek `CI |` na `CI | analiza |`. Zachowaj wyrażenia GitHuba po tym prefiksie.

```bash
git add .github/workflows/ci.yml
git commit -m "Rozpocznij Lab 5 CI"
git push -u origin lab5/twoj-login
```

Otwórz pull request `Lab 5 — twoj-login` z własnej gałęzi do `main`. W zakładce **Checks** znajdź przebieg bazowego CI. W grafie wskaż, gdzie backend jest budowany ponownie. Zapisz link do przebiegu.

## 2. Zbuduj własny workflow

W edytorze zapisz kopię `ci.yml` jako `.github/workflows/ci-optimized.yml`. Zmień `name` na `CI Optimized — twoj-login`, a początek `run-name` na `CI Optimized |`. W nagłówku zachowaj `on`, `concurrency` i uprawnienie `contents: read`.

Zastąp sekcję `jobs` dwoma niezależnymi zadaniami na runnerach `ubuntu-24.04`.

| Zadanie | Kroki | Artefakt |
| --- | --- | --- |
| `backend` | Checkout, konfiguracja .NET 8, restore, build, test i publish w `Release` | `backend-publish` |
| `frontend` | Checkout, konfiguracja Node.js 24, `npm ci`, test i build | `frontend-dist` |

Wykorzystaj akcje i ścieżki z bazowego pliku. Zbuduj projekt `ProductApi.Tests`, który ma odwołanie do projektu API. Po restore dodaj `--no-restore` w poleceniu build. Po build użyj `--no-build` w poleceniach test i publish. Polecenia frontendu wykonuj w `lab5/sample-ci/frontend`, a w `upload-artifact` zachowaj ścieżkę względem katalogu głównego repozytorium. Usuń `needs` odwołujące się do zadań z pliku bazowego.

```bash
git add .github/workflows/ci-optimized.yml
git commit -m "Dodaj równoległy workflow CI"
git push
```

W PR-ze sprawdź, czy oba zadania uruchamiają się niezależnie i kończą sukcesem. Otwórz przebieg w **Actions** i znajdź oba artefakty. Jeśli przebieg jest czerwony, rozwiń pierwszy nieudany krok i popraw jego przyczynę.

## 3. Pokaż wykrycie błędu i poprawkę

1. W [`app.test.js`](sample-ci/frontend/app.test.js) zmień jedną oczekiwaną wartość tak, aby test zakończył się nieudaną asercją. Zacommituj zmianę i wypchnij ją do swojego PR-a.
2. Poczekaj na zakończenie przebiegu. Zapisz link oraz oczekiwaną i otrzymaną wartość z logu. Sprawdź wynik obu zadań.
3. Przywróć poprawną wartość w kolejnym commicie i wypchnij zmianę. Zapisz link do zielonego przebiegu. Odczekanie na czerwony przebieg zachowuje dowód, zanim kolejny push uruchomi mechanizm anulowania starszych przebiegów.

## 4. Oddaj pracę

W opisie swojego PR-a podaj linki do bazowego, czerwonego i końcowego zielonego przebiegu. Wskaż nazwę nieudanego testu i oba artefakty z zielonego przebiegu. Jednym zdaniem wyjaśnij, które zadania mogą działać równolegle. Pozostaw PR otwarty do sprawdzenia.
