FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS base
USER $APP_UID
WORKDIR /app

FROM mcr.microsoft.com/dotnet/sdk:10.0 AS publish
WORKDIR /src

# Copy .csproj only, then restore to maximize restore cache reuse.
COPY WhisperApi/*.csproj WhisperApi/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet restore WhisperApi/WhisperApi.csproj

COPY WhisperApi/ WhisperApi/
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet publish WhisperApi/WhisperApi.csproj -c Release -o /app/publish
RUN dotnet tool install --global CSnakes.Stage
ENV PATH="/root/.dotnet/tools:${PATH}"
RUN --mount=type=cache,target=/root/.cache/py \
    setup-python --python 3.12 --venv /app/venv --pip-requirements WhisperApi/app/requirements.txt --verbose

FROM base AS final
WORKDIR /app
COPY --from=publish /app/publish .
COPY --from=publish /root/.config/CSnakes /home/app/.config/CSnakes
COPY --from=publish /app/venv /app/venv
EXPOSE 8080
ENTRYPOINT ["dotnet", "WhisperApi.dll"]