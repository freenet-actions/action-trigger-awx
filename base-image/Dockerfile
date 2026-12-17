FROM python:3.13-slim-trixie

ENV PYTHONUNBUFFERED=1

RUN apt-get update \
  && apt-get upgrade -y \
  && apt-get install -y --no-install-recommends bash curl openssl ca-certificates \
  && apt-get clean \
  && rm -rf /var/lib/apt/lists/*

ADD requirements.txt /requirements.txt

RUN pip install --no-cache-dir --require-hashes --only-binary=:all: --no-deps -r /requirements.txt

# Forward-compatibility patch for awxkit's HelpfulArgumentParser: argparse in
# Python >= 3.12 passes an extra `intermixed` positional to _parse_known_args,
# which the awxkit 24.6.1 override does not accept. awxkit is unmaintained.
RUN python - <<'PY'
import pathlib, awxkit.cli.utils
p = pathlib.Path(awxkit.cli.utils.__file__)
src = p.read_text()
src = src.replace(
    "    def _parse_known_args(self, args, ns):\n",
    "    def _parse_known_args(self, args, ns, *_a, **_kw):\n",
)
src = src.replace(
    "return super(HelpfulArgumentParser, self)._parse_known_args(args, ns)",
    "return super(HelpfulArgumentParser, self)._parse_known_args(args, ns, *_a, **_kw)",
)
p.write_text(src)
PY
