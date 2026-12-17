# awxkit Base Image

Basis-Image für diese Action: liefert das `awx`-CLI und den `awxkit.api`-Python-Client
fertig installiert. Das [Dockerfile der Action](../Dockerfile) baut mit
`FROM ghcr.io/freenet-actions/awxkit_base:latest` darauf auf.

* Basis: `python:3.13-slim-trixie` (Debian Trixie)
* Image: `ghcr.io/freenet-actions/awxkit_base` (Tags `latest` und `<run_number + 300>`, fortlaufend ab den alten Tags bis 296)
* Architekturen: `linux/amd64` und `linux/arm64`, nativ gebaut
* Workflow: [`build-base-image.yml`](../.github/workflows/build-base-image.yml)

Bis Dezember 2026 wurde das Image in `freenet-group/container-base-images` gebaut.

## Aufbau

```
base-image/
├── Dockerfile
├── requirements.in           # direkte pip-Deps
├── requirements.txt          # gepinnt + sha256-hashed (pip-compile)
└── script/
    ├── prepare.sh            # Version + OCI-Labels als Job-Outputs
    ├── build-arch.sh         # buildx --load, Trivy, awx-Smoke-Test, push-by-digest
    └── merge-manifest.sh     # imagetools create + Index-Annotations
```

## Build

| Auslöser | Build, Trivy, Smoke-Test | Push nach GHCR |
|---|---|---|
| Pull Request mit Änderung unter `base-image/` | ja | nein |
| Push auf `main` mit Änderung unter `base-image/` | ja | ja |
| Sonntags 04:00 UTC (Cron) | ja | ja |
| `workflow_dispatch` | ja | nur auf `main` |

Der wöchentliche Rebuild zieht Sicherheitsupdates des Python-Basis-Images und
`apt-get upgrade` nach, auch wenn sich in diesem Repo nichts ändert.
Trivy bricht bei `CRITICAL`-Funden mit vorhandenem Fix ab; der Smoke-Test
`awx --help` fängt ein CLI, das zwar baut, aber nicht startet.

Lokaler Sanity-Test (aus `base-image/`):

```bash
docker build --pull -t awxkit_base_test .
docker run --rm awxkit_base_test awx --help
```

## Sonderfälle / bewusste Einschränkungen

Bitte vor Änderungen an Pins oder Base-Image lesen – die Kombination ist heikel.

### 1. `python:3.13` (nicht 3.14)

`awxkit 24.6.1` ist der letzte veröffentlichte awxkit-Release auf PyPI. Er
subclassed `argparse.ArgumentParser` in
[`awxkit/cli/utils.py`](https://github.com/ansible/awx/blob/24.6.1/awxkit/awxkit/cli/utils.py)
und überschreibt `_parse_known_args` mit der alten Signatur. Neuere Python-Versionen
rufen die Methode mit einem zusätzlichen Argument auf → `TypeError`.

Das [Dockerfile](Dockerfile) patcht die Signatur direkt nach `pip install`
(`*_a, **_kw` werden an `super()` durchgereicht). Verifiziert ist das nur gegen
Python 3.13; Dependabot ignoriert deshalb `python >= 3.14`
([dependabot.yml](../.github/dependabot.yml)).

### 2. `setuptools<82`

`awxkit.cli` importiert `pkg_resources`, das ab `setuptools>=82` fehlt
(`ModuleNotFoundError: No module named 'pkg_resources'`). Mit 84.1.0 ist der
Build im November 2026 genau daran gescheitert. Dependabot ignoriert deshalb
`setuptools >= 82`; ein Bump, der trotzdem durchkommt, fällt im PR am
Smoke-Test auf.

Zu [CVE-2026-59890](https://github.com/advisories/GHSA-h35f-9h28-mq5c)
(setuptools sdist MANIFEST.in Unicode-Bypass auf macOS APFS/HFS+, gefixt in
83.0.0): Der Angriffsvektor existiert in diesem Image nicht (kein sdist-Build,
Basis ist Linux).

### 3. `awxkit==24.6.1`

Es gibt keinen neueren awxkit-Release auf PyPI und keinen Upstream-Fix für
[CVE-2026-52902](https://github.com/advisories/GHSA-g29c-rgq6-gxgj)
(Path Traversal bei `awx --conf.format yaml import` mit manipulierter YAML).
Die Action ruft `awx` nur mit eigenen Argumenten auf; der Angriffsvektor
`AV:L / UI:R` setzt einen interaktiven Nutzer voraus, den es hier nicht gibt.

Sobald upstream einen Fix (> 24.6.1) veröffentlicht:

1. Version in [requirements.in](requirements.in) anheben.
2. `requirements.txt` neu erzeugen (siehe unten).
3. setuptools-Pin und argparse-Patch prüfen – braucht upstream `pkg_resources`
   und die alte Signatur nicht mehr, entfallen beide Sonderfälle samt
   `ignore`-Regeln in `dependabot.yml`.

## Rebuild der `requirements.txt`

Aus dem Verzeichnis `base-image/`:

```bash
docker run --rm -v "$PWD:/w" -w /w python:3.13-slim-trixie sh -c \
  "pip install pip-tools && pip-compile --generate-hashes --allow-unsafe \
   --resolver=backtracking --output-file=requirements.txt requirements.in"
```

`pip-compile` sammelt Hashes für alle Wheel-Plattformen von PyPI, ein Aufruf
deckt amd64 und arm64 ab.
