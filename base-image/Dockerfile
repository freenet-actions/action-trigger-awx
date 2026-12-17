# --- Build stage: awxkit wheel from a pinned ansible/awx devel commit ---------
FROM python:3.13-slim-trixie AS awxkit-build

# Pinned by .github/workflows/update-awxkit.yml (weekly update PR).
# AWX_COMMIT is the latest ansible/awx devel commit touching awxkit/,
# AWX_ARCHIVE_SHA256 the sha256 of its GitHub source archive.
ARG AWX_COMMIT=8565291e43e17cd1ee5333e82e57aeb230e6574e
ARG AWX_ARCHIVE_SHA256=659174a0b194d56d6791ac5b4565de33eebf64f087de430295b25d513f98f369

COPY requirements-build.txt /tmp/requirements-build.txt
RUN pip install --no-cache-dir --require-hashes --only-binary=:all: --no-deps -r /tmp/requirements-build.txt

# devel has no VERSION file and setuptools_scm would need the git history, so
# the version is written explicitly as a post-24.6.1 dev release:
# 24.6.2.dev0+g<commit[:12]> (PEP 440, sorts above the last release 24.6.1).
RUN set -eux; \
    python -c 'import sys, urllib.request; urllib.request.urlretrieve(sys.argv[1], sys.argv[2])' \
      "https://github.com/ansible/awx/archive/${AWX_COMMIT}.tar.gz" /tmp/awx.tar.gz; \
    echo "${AWX_ARCHIVE_SHA256}  /tmp/awx.tar.gz" | sha256sum -c -; \
    mkdir /tmp/src; \
    tar -xzf /tmp/awx.tar.gz -C /tmp/src --strip-components=1 "awx-${AWX_COMMIT}/awxkit"; \
    echo "24.6.2.dev0+g$(echo "${AWX_COMMIT}" | cut -c1-12)" > /tmp/src/awxkit/VERSION; \
    pip wheel --no-cache-dir --no-deps --no-build-isolation -w /wheels /tmp/src/awxkit

# --- Final image ----------------------------------------------------------------
FROM python:3.13-slim-trixie

ENV PYTHONUNBUFFERED=1

RUN apt-get update \
  && apt-get upgrade -y \
  && apt-get install -y --no-install-recommends bash curl openssl ca-certificates \
  && apt-get clean \
  && rm -rf /var/lib/apt/lists/*

ADD requirements.txt /requirements.txt

RUN pip install --no-cache-dir --require-hashes --only-binary=:all: --no-deps -r /requirements.txt

# awxkit's dependencies come from requirements.txt (hashed); the wheel itself
# was built from the hash-verified source archive in the build stage.
RUN --mount=type=bind,from=awxkit-build,source=/wheels,target=/tmp/wheels \
    pip install --no-cache-dir --no-index --no-deps /tmp/wheels/awxkit-*.whl
