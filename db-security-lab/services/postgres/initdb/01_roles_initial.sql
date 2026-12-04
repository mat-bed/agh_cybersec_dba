-- 01_roles_initial.sql
-- Role startowe (przed hardeningiem w Blokach 2 i 3).
--
-- Ten plik tworzy WYŁĄCZNIE konta (role) przy pierwszej inicjalizacji klastra.
-- Schematy, tabele, dane oraz GRANT-y powstają w notebooku:
--   notebooks/00_generowanie_danych.ipynb
-- Dzięki temu notebook 00 jest jedynym źródłem schematu i zawartości.

-- Konto aplikacyjne używane przez app-demo
CREATE ROLE app_user WITH LOGIN PASSWORD 'AppUserSecret123!';

-- Konto serwisowe do scenariuszy audytowych
CREATE ROLE svc_reporting WITH LOGIN PASSWORD 'ReportingPass123!';

-- Konto użytkownika do testów RLS / RBAC
CREATE ROLE "m.kowalski" WITH LOGIN PASSWORD 'KowalskiPass123!';

-- Konto tymczasowe do testów limitów (VALID UNTIL / CONNECTION LIMIT)
CREATE ROLE guest_temp WITH LOGIN PASSWORD 'GuestTempPass123!';
