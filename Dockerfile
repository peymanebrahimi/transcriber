FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS base
ARG APP_UID=1000
RUN useradd -u $APP_UID -m app
WORKDIR /app
EXPOSE 8080

FROM mcr.microsoft.com/dotnet/sdk:10.0 AS publish
WORKDIR /src

COPY WhisperApi/*.csproj WhisperApi/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet restore WhisperApi/WhisperApi.csproj

COPY WhisperApi/ WhisperApi/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet publish WhisperApi/WhisperApi.csproj -c Release -o /app/publish
RUN dotnet tool install --global CSnakes.Stage
ENV PATH="/root/.dotnet/tools:${PATH}"
RUN --mount=type=cache,target=/root/.cache/pip \
    setup-python --python 3.12 --venv /app/venv --pip-requirements WhisperApi/app/requirements.txt --verbose

FROM base AS final
WORKDIR /app
COPY --from=publish /app/publish .
COPY --from=publish /root/.config/CSnakes /home/app/.config/CSnakes
COPY --from=publish --chown=app:app /app/venv /app/venv
#RUN chmod +x /app/venv/bin/python3
USER app
ENV Python3_ROOT_DIR=/app/venv
ENTRYPOINT ["dotnet", "WhisperApi.dll"]