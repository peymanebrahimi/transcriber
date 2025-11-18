# syntax=docker/dockerfile:1.4
# NOTE: `WhisperApi.csproj` references Python 3.12.4. The `pybase` image
# below currently uses Python 3.10; consider updating the `pybase` tag to
# `python:3.12.4-slim` (or `python:3.12-slim`) to match the project and avoid
# runtime incompatibilities between the embedded Python and the app's expected
# runtime.

############################
# Stage 0: ffmpeg (prebuilt, no apt)
############################
FROM jrottenberg/ffmpeg:6.0-alpine AS ffmpeg

############################
# Stage 1: Python runtime base
# This stage provides the Python interpreter and a stable layer for installing
# tooling (uv/pip). Keep heavy, frequently-changing installs out of this stage
# to maximize cache reuse.
############################
FROM python:3.12.4-slim-bookworm AS pybase
WORKDIR /opt/py
# Pre-install uv in base to keep layer reusable. Use BuildKit pip cache.
RUN --mount=type=cache,target=/root/.cache/pip \
    python -m pip install --no-cache-dir uv
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

############################
# Stage 2: Python deps (heavy, cached)
# Installs Whisper and dependencies ONCE.
############################
FROM pybase AS pydeps
WORKDIR /opt/py

# Use BuildKit caches to persist wheel/download caches across builds.
# Cache both `uv` and pip caches since `uv` (a fast installer) and pip may
# use separate cache directories. This reduces network downloads on subsequent
# builds. The `uv pip install --system` command installs the wheel files into
# the system site-packages under `/usr/local`.
RUN --mount=type=cache,target=/root/.cache/uv \
    --mount=type=cache,target=/root/.cache/pip \
    uv pip install --system openai-whisper==20240930

# Optional: if you have extra Python libs, install them here
# RUN --mount=type=cache,target=/root/.cache/uv uv pip install --system <more-packages>

############################
# Stage 3: Build ASP.NET Core (cached restore/publish)
############################
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

# Copy csproj separately to maximize restore cache
COPY WhisperApi/*.csproj WhisperApi/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet restore WhisperApi/WhisperApi.csproj

# Copy the rest of the source and publish
COPY WhisperApi/ WhisperApi/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet publish WhisperApi/WhisperApi.csproj -c Release -o /app/publish

############################
# Stage 4: Final runtime (ASP.NET + Python + ffmpeg)
############################
FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS final
WORKDIR /app

# Bring ffmpeg binaries without apt
COPY --from=ffmpeg /usr/local /usr/local

# Bring Python runtime and installed site-packages. Because `pydeps` is built
# FROM `pybase`, the `/usr/local` tree in `pydeps` contains the interpreter
# scripts and system-installed packages (site-packages). Copying `/usr/local`
# from `pydeps` preserves the interpreter binaries, scripts (e.g. pip/uv entry
# points) and the installed libraries in one layer which is cache-friendly.
# If you later switch `pydeps` to be based on a different base image, ensure
# the interpreter itself is copied from the appropriate stage (for example
# copy `/usr/bin/python3.12` and `/usr/lib/python3.12` from `pybase`).
COPY --from=pydeps /usr/local /usr/local

# Copy ASP.NET app
COPY --from=build /app/publish .

# Copy Python application code
COPY WhisperApi/Python /app/Python

# Environment for Python and API
ENV PATH="/usr/local/bin:${PATH}" \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

EXPOSE 8080
ENTRYPOINT ["dotnet", "WhisperApi.dll"]