# Contributing / Cómo colaborar

English and Spanish are welcome. A documented negative result can save someone else a failed purchase. Use only equipment and networks you are authorized to test.

## Hardware

1. Search existing [reports](reports/observations.csv) and issues by USB ID. Record the revision printed on the adapter if available.
2. Run the [read-only lookup](docs/offline.md). A lookup is evidence of identification only. You never need to root a phone or load a module to contribute.
3. Use the hardware issue form. Distinguish USB enumeration, driver binding, association, IPv4, Android validation and default network. Mark untested stages as unknown.
4. For a reproducible result, add a short note under `docs/` using [the original report](docs/field-test.md) as a model. Add the corresponding row to `reports/observations.csv`. Use only `yes`, `no` or `unknown` in outcome columns. Explain conflicting results in the note.

## Code and data

- Fork the repo and use a branch for one coherent change. Explain the user-visible effect and relevant Android or Python version.
- For a new alias, cite an upstream source and the exact revision or document a sanitized device observation. Keep the v4 snapshot intact. Propose new target support separately from the historical catalog, with a test that distinguishes both.
- Regenerate the web data with `python3 tools/build_catalog.py` after changing reports. Run `bash tools/check.sh` before submitting. Regenerate the offline download via `python3 tools/pack.py` when deploying the website.
- Include a regression test or reproducible steps. Disclose automated assistance and verify its output. Reviewers consider substance, accuracy, privacy and maintainability.
- Do not submit duplicate reports, cosmetic churn, raw logs, credentials, kernel binaries or firmware. Never ask contributors to disable device protections.
- Contributions are under the project license unless an existing component specifies its own terms. Preserve third-party notices. Be respectful, credit prior work and focus reviews on the change.

## En español

Busca el ID antes de abrir un informe. Indica la revisión del adaptador, el modelo, Android, kernel y el último paso que comprobaste. Puedes aportar una detección sin root. Si solo consultaste el ID, deja los demás resultados como desconocidos. Evita capturas y registros completos.

Para una prueba repetible, añade una nota en `docs/` y una fila en `reports/observations.csv`. Usa `yes`, `no` o `unknown` para los resultados. Regenera la web con `python3 tools/build_catalog.py` y ejecuta `bash tools/check.sh`. Explica qué probaste, qué quedó pendiente y cualquier asistencia automatizada. Conserva los créditos y las licencias. Agrupa los cambios relacionados en una sola propuesta.

## First projects / Para empezar

- Add a synthetic test for a composite USB adapter with a storage interface and a Wi-Fi interface.
- Document a phone where Android restricts sysfs and verify the manual fallback.
- Improve small-screen table accessibility and add a keyboard-only test plan.
- Reproduce the existing TP-Link case and compare results without sharing network identifiers.
