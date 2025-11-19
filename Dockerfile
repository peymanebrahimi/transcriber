# syntax=docker/dockerfile:1.4
# Multi-stage Dockerfile optimized for efficiency, CPU performance, and CSnakes integration.

############################
# Stage 0: FFmpeg (prebuilt, minimal)
############################
FROM jrottenberg/ffmpeg:6.0-alpine AS ffmpeg
# Provides compiled ffmpeg/ffprobe binaries.

############################
# Stage 1: Python Base (interpreter)
############################
FROM python:3.12.4-slim-bookworm AS pybase
WORKDIR /opt/py

# Upgrade pip and related tools using BuildKit pip cache.
RUN --mount=type=cache,target=/root/.cache/pip \
    python -m pip install --upgrade pip setuptools wheel --no-cache-dir

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

############################
# Stage 2: Python Dependencies (faster-whisper)
############################
FROM pybase AS pydeps
WORKDIR /opt/py

# Install faster-whisper (efficient CPU LLM) and dependencies.
# Uses BuildKit pip cache to speed up rebuilds and minimizes final image size.
COPY WhisperApi/Python/requirements.txt .

RUN --mount=type=cache,target=/root/.cache/pip \
    python -m pip install --no-cache-dir -r requirements.txt

# Copy Python application code (loader.py, transcriber.py)
COPY WhisperApi/Python/loader.py .
COPY WhisperApi/Python/transcriber.py .

############################
# Stage 3: .NET Build (compile ASP.NET app)
############################
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

# Copy .csproj only, then restore to maximize restore cache reuse.
COPY WhisperApi/*.csproj WhisperApi/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet restore WhisperApi/WhisperApi.csproj

# Copy remaining source and publish.
COPY WhisperApi/ WhisperApi/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet publish WhisperApi/WhisperApi.csproj -c Release -o /app/publish

RUN dotnet tool install --global CSnakes.Stage
ENV PATH="/root/.dotnet/tools:${PATH}"
RUN setup-python --python 3.12 --venv /app/venv --pip-requirements WhisperApi/Python/requirements.txt --verbose

############################
# Stage 4: Final Runtime (ASP.NET + Python + ffmpeg)
############################
FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS final
WORKDIR /app

# Copy ffmpeg binaries into /usr/local so ffmpeg and ffprobe are on PATH.
# faster-whisper will use this for audio extraction.
COPY --from=ffmpeg /usr/local /usr/local

# Copy the complete `/usr/local` from `pydeps`. This includes:
# 1. The Python 3.12 interpreter and standard libraries.
# 2. All installed Python packages (like faster-whisper) in site-packages.
# CSnakes will use this global, consolidated environment.
COPY --from=pydeps /usr/local /usr/local

# Copy the published .NET application.
COPY --from=build /app/publish .

# Copy Python application code (loader.py, transcriber.py) to the
# directory specified by the C# code's .WithHome(home) logic (i.e., /app/Python).
# Ensure the files are present in the final image's working directory structure.
COPY --from=pydeps /opt/py/loader.py /app/Python/
COPY --from=pydeps /opt/py/transcriber.py /app/Python/

COPY --from=build /root/.config/CSnakes /home/app/.config/CSnakes
COPY --from=build /app/venv /app/venv

# Set environment for optimal Python and .NET runtime behavior.
# The PATH should already be correct for /usr/local/bin, where Python executables reside.
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PYTHON3_ROOT_DIR=/usr/local

EXPOSE 8080
ENTRYPOINT ["dotnet", "WhisperApi.dll"]