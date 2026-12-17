# awxkit Base Image

Basis-Image für diese Action: liefert das `awx`-CLI und den `awxkit.api`-Python-Client
fertig installiert. Das [Dockerfile der Action](../Dockerfile) baut mit
`FROM ghcr.io/freenet-actions/awxkit_base:latest` darauf auf.

* Basis: `python:3.13-slim-trixie` (Debian Trixie)
* awxkit: aus dem `devel`-Branch von [`ansible/awx`](https://github.com/ansible/awx/tree/devel/awxkit), gepinnt auf einen Commit
* Image: `ghcr.io/freenet-actions/awxkit_base` (Tags `latest` und `<run_number + 300>`, fortlaufend ab den alten Tags bis 296)
* Architekturen: `linux/amd64` und `linux/arm64`, nativ gebaut
* Workflows: [`build-base-image.yml`](../.github/workflows/build-base-image.yml) (Build),
  [`update-awxkit.yml`](../.github/workflows/update-awxkit.yml) (awxkit-Pin)

Bis Dezember 2026 wurde das Image in `freenet-group/container-base-images` gebaut.

## Aufbau

```
base-image/
├── Dockerfile                # Build-Stufe (awxkit-Wheel) + finales Image
├── requirements.in           # Laufzeit-Deps inkl. der awxkit-Abhängigkeiten
├── requirements.txt          # gepinnt + sha256-hashed (pip-compile)
├── requirements-build.in     # setuptools für den Wheel-Build
├── requirements-build.txt    # gepinnt + sha256-hashed (pip-compile)
└── script/
    ├── prepare.sh            # Version (24.6.2.dev0+g<commit>) + OCI-Labels als Job-Outputs
    ├── build-arch.sh         # buildx --load, Trivy, awx-Smoke-Test, push-by-digest
    └── merge-manifest.sh     # imagetools create + Index-Annotations
```

## awxkit aus `devel`

Auf PyPI ist 24.6.1 der letzte awxkit-Release. `devel` enthält seitdem unter
anderem den Umstieg von `pkg_resources` auf `importlib.metadata`, die
Python-3.13-Kompatibilität des CLI und einen Fix für Path Traversal in
`awxkit/yaml_file.py` (`405c56e`).

Der Pin steht im [Dockerfile](Dockerfile):

```dockerfile
ARG AWX_COMMIT=<40-stelliger Commit>         # neuester devel-Commit, der awxkit/ ändert
ARG AWX_ARCHIVE_SHA256=<sha256>              # Hash des GitHub-Quellarchivs dieses Commits
```

Die Build-Stufe lädt `https://github.com/ansible/awx/archive/<commit>.tar.gz`,
prüft den Hash, entpackt nur `awxkit/` und baut daraus ein Wheel. Weil `devel`
keine `VERSION`-Datei hat und `setuptools_scm` die Git-Historie bräuchte, wird
die Version explizit gesetzt: `24.6.2.dev0+g<commit[:12]>`. Sie sortiert nach
PEP 440 über 24.6.1; `awx --version` zeigt sie an.

Das finale Image installiert die Abhängigkeiten aus `requirements.txt` mit
Hashes und das awxkit-Wheel mit `--no-deps`. Die awxkit-Abhängigkeiten
(`PyYAML`, `requests`, `packaging`) stehen deshalb in `requirements.in`;
ändern sie sich in `awxkit/setup.py`, muss `requirements.in` nachgezogen werden.

### Wöchentliches Update

[`update-awxkit.yml`](../.github/workflows/update-awxkit.yml) läuft montags um
05:00 UTC (und per `workflow_dispatch`). Gibt es einen neueren devel-Commit
mit Änderungen unter `awxkit/`, setzt der Workflow Commit und Archiv-Hash neu,
baut das Image (amd64), prüft `awx --help` und `awx --version` und öffnet einen
Draft-PR auf dem Branch `chore/update-awxkit-devel` (bzw. aktualisiert ihn).

Ein mit `GITHUB_TOKEN` geöffneter PR löst keine weiteren Workflows aus. Den
vollen PR-Build (amd64 + arm64, Trivy) startet Schließen und Wiederöffnen des
PRs. Nach dem Merge baut `build-base-image.yml` und veröffentlicht `latest`.

## Build

| Auslöser | Build, Trivy, Smoke-Test | Push nach GHCR |
|---|---|---|
| Pull Request mit Änderung unter `base-image/` | ja | nein |
| Push auf `main` mit Änderung unter `base-image/` | ja | ja |
| Sonntags 04:00 UTC (Cron) | ja | ja |
| `workflow_dispatch` | ja | nur auf `main` |

Der wöchentliche Rebuild zieht Sicherheitsupdates des Python-Basis-Images und
`apt-get upgrade` nach, auch wenn sich in diesem Repo nichts ändert. Den
awxkit-Stand ändert er nicht – das tut nur ein gemergter Update-PR.
Trivy bricht bei `CRITICAL`-Funden mit vorhandenem Fix ab; der Smoke-Test
`awx --help` / `awx --version` fängt ein CLI, das zwar baut, aber nicht startet.

Lokaler Sanity-Test (aus `base-image/`):

```bash
docker build --pull -t awxkit_base_test .
docker run --rm awxkit_base_test awx --help
docker run --rm awxkit_base_test awx --version
```

## Sonderfälle / bewusste Einschränkungen

### `python:3.13` (noch nicht 3.14)

awxkit `devel` ist hier nur gegen Python 3.13 geprüft. Dependabot ignoriert
deshalb `python >= 3.14` ([dependabot.yml](../.github/dependabot.yml)). Vor dem
Freigeben: Image mit 3.14 bauen und die Action gegen AWX testen.

### `devel` ist kein Release

`devel` wird von Red Hat für AWX/AAP weiterentwickelt. Ein Update-PR kann
Verhaltensänderungen enthalten, die `awx --help` nicht zeigt (z. B. bei
Authentifizierung oder Gateway-Anbindung). Die Commit-Liste im Update-PR vor
dem Merge lesen.

### CVE-2026-52902

Der [Advisory](https://github.com/advisories/GHSA-g29c-rgq6-gxgj) (Path
Traversal bei `awx --conf.format yaml import`) gilt für awxkit `<= 24.6.1` und
nennt keine gefixte Version. `devel` enthält mit `405c56e` („Fix path traversal
in awxkit YAML“) sehr wahrscheinlich den Fix; die Zuordnung zur CVE ist im
Commit nicht dokumentiert.

## Rebuild der Requirements

Aus dem Verzeichnis `base-image/`:

```bash
docker run --rm -v "$PWD:/w" -w /w python:3.13-slim-trixie sh -c \
  "pip install pip-tools \
   && pip-compile --generate-hashes --allow-unsafe --resolver=backtracking \
      --output-file=requirements.txt requirements.in \
   && pip-compile --generate-hashes --allow-unsafe --resolver=backtracking \
      --output-file=requirements-build.txt requirements-build.in"
```

`pip-compile` sammelt Hashes für alle Wheel-Plattformen von PyPI, ein Aufruf
deckt amd64 und arm64 ab.
