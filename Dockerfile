# syntax=docker/dockerfile:1
#
# The FLO service with bruce as one image. CI publishes it as
# ghcr.io/thegridelectric/gwflo:<YYYYMMDD>__<short sha> (image.yml); a
# local build takes the same tag with a __dirty suffix (README "The
# image").
#
# The image is laid out as the packaging expects: the two checkouts side
# by side under /src and bruce editable with its .git, so every
# recommendation records bruce's commit. bruce comes in as a second build
# context named `bruce`; CI checks out thdfw/optimal-flexibility at the
# commit BRUCE_COMMIT names, and a local build points it at the sibling:
#
#     docker build --build-context bruce=../optimal-flexibility \
#         -t gwflo:<YYYYMMDD>__<short sha>__dirty .
#
# The image runs `gwflo rabbit`. Every setting is a GWFLO_ environment
# variable (template.env lists them); no .env is baked in. bruce's transition matrices are read
# from BRUCE_BASE_PATH, a mount.

FROM python:3.12-slim-bookworm AS build
COPY --from=ghcr.io/astral-sh/uv:0.12.23 /uv /usr/local/bin/uv
ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy UV_PYTHON_DOWNLOADS=never
WORKDIR /src/optimal-flexibility
COPY --from=bruce pyproject.toml uv.lock LICENSE ./
COPY --from=bruce src/ src/
COPY --from=bruce .git/ .git/
WORKDIR /src/gridworks-flo
COPY pyproject.toml uv.lock README.md LICENSE ./
COPY src/ src/
RUN uv sync --locked --no-dev --extra bruce && rm -rf /root/.cache/uv

FROM python:3.12-slim-bookworm
RUN apt-get update \
    && apt-get install -y --no-install-recommends git \
    && rm -rf /var/lib/apt/lists/* \
    && git config --system --add safe.directory /src/optimal-flexibility
COPY --from=build /src /src
RUN groupadd --gid 1000 flo \
    && useradd --uid 1000 --gid 1000 --create-home flo
USER flo
WORKDIR /home/flo
ENV PATH="/src/gridworks-flo/.venv/bin:$PATH"
ENTRYPOINT ["gwflo"]
CMD ["rabbit"]
