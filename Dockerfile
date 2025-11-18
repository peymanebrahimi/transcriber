# Use BuildKit features (cache mounts) to persist apt and pip caches between builds
# Requires Docker BuildKit. See build instructions below.
# syntax=docker/dockerfile:1.4

FROM python:3.10-slim-bookworm

# Use BuildKit cache mounts so apt packages (ffmpeg, git) are not re-downloaded every build.
RUN --mount=type=cache,target=/var/cache/apt \
	--mount=type=cache,target=/var/lib/apt \
	apt-get update && apt-get install -y --no-install-recommends ffmpeg \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Install uv (fast package manager)
RUN pip install uv

# Copy only the transcription script
COPY transcribe.py /app/transcribe.py
# Copy Whisper repo from your host into the image
COPY whisper /app/whisper

# Install Whisper from local repo
RUN --mount=type=cache,target=/root/.cache/pip \
    uv pip install --system /app/whisper

# Default command: run the script, expecting a file path argument
ENTRYPOINT ["python", "transcribe.py"]
