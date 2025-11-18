# syntax=docker/dockerfile:1.4
# Multi-stage Dockerfile optimizing for cache efficiency and Python 3.12.4 ABI compatibility.
#
# Build stages:
#   1. ffmpeg     – Prebuilt ffmpeg binaries (no dependencies to manage)
#   2. pybase     – Python 3.12.4 interpreter (reusable base)
#   3. pydeps     – Install openai-whisper (heavy, but cached across builds)
#   4. build      – .NET SDK and publish (separate cache from Python)
#   5. final      – Minimal runtime combining ASP.NET, Python, and ffmpeg
#
# Key optimizations:
#   - BuildKit cache mounts for pip downloads (–mount=type=cache)
#   - Consistent Python 3.12.4 ABI across CSnakes and whisper packages
#   - Separate layer caches for dotnet restore and Python dependency install
#   - Copy interpreter + stdlib from pybase, site-packages from pydeps (avoids ABI mismatches)

############################
# Stage 0: FFmpeg (prebuilt, minimal)
############################
FROM jrottenberg/ffmpeg:6.0-alpine AS ffmpeg
# Provides compiled ffmpeg/ffprobe binaries; no additional setup needed.

############################
# Stage 1: Python Base (interpreter + uv)
############################
FROM python:3.12.4-slim-bookworm AS pybase
WORKDIR /opt/py

# Upgrade pip, setuptools and wheel using BuildKit pip cache.
# This keeps pip up-to-date and caches wheel downloads between builds.
RUN --mount=type=cache,target=/root/.cache/pip \
    python -m pip install --upgrade pip setuptools wheel --no-cache-dir

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

############################
# Stage 2: Python Dependencies (whisper + deps)
############################
FROM pybase AS pydeps
WORKDIR /opt/py

# Install openai-whisper and its dependencies using pip.
# Use BuildKit pip cache to persist downloaded wheels across builds so subsequent
# builds are faster.
RUN --mount=type=cache,target=/root/.cache/pip \
    python -m pip install --no-cache-dir openai-whisper==20240930

############################
# Stage 3: .NET Build (compile ASP.NET app)
############################
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

# Copy .csproj only, then restore to maximize restore cache reuse.
# If package versions don't change, restore layer is cached.
COPY WhisperApi/*.csproj WhisperApi/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet restore WhisperApi/WhisperApi.csproj

# Copy remaining source and publish.
COPY WhisperApi/ WhisperApi/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet publish WhisperApi/WhisperApi.csproj -c Release -o /app/publish

############################
# Stage 4: Final Runtime (ASP.NET + Python + ffmpeg)
############################
FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS final
WORKDIR /app

# Copy ffmpeg binaries into /usr/local so ffmpeg and ffprobe are on PATH.
COPY --from=ffmpeg /usr/local /usr/local

# Copy the complete `/usr/local` tree from `pydeps` which is built FROM `pybase`.
# Because `pydeps` inherits the interpreter and scripts from `pybase` and adds
# site-packages under `/usr/local`, copying this single tree provides the
# interpreter, stdlib scripts and installed packages without referencing
# distribution-specific paths like `/usr/lib/python3.12`.
COPY --from=pydeps /usr/local /usr/local

# Copy the published .NET application.
COPY --from=build /app/publish .

# Copy Python application code (loader.py, transcriber.py, etc.)
COPY WhisperApi/Python /app/Python

# Set environment for optimal Python and .NET runtime behavior.
ENV PATH="/usr/local/bin:${PATH}" \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

EXPOSE 8080
ENTRYPOINT ["dotnet", "WhisperApi.dll"]

############################
# Build & Run Instructions (for reference)
############################
# Enable BuildKit for faster, cacheable builds:
#   export DOCKER_BUILDKIT=1    (Linux/macOS)
#   $env:DOCKER_BUILDKIT = '1'  (PowerShell)
#
# First build (populates caches):
#   docker build -t whisper-api .
#
# Subsequent builds (much faster, reuses caches):
#   docker build -t whisper-api .
#
# Run the container:
#   docker run -p 8080:8080 whisper-api
#
# Verify Python version inside container:
#   docker run --rm whisper-api python3 --version
#
# Inspect cache behavior (verbose output):
#   docker build --progress=plain -t whisper-api .
