using CSnakes.Runtime;
using Microsoft.Extensions.Options;
using WhisperApi.Models;

var builder = WebApplication.CreateBuilder(args);

// Configure Python runtime
var pythonBuilder = builder.Services.WithPython();
var home = Path.Join(Environment.CurrentDirectory, "Python");
var venv = Path.Join(home, ".venv");

pythonBuilder
    .WithHome(home)
    .WithVirtualEnvironment(venv)
    // .FromNuGet("3.12.4")
    // .FromEnvironmentVariable("Python3_ROOT_DIR", "3.12")
    .FromRedistributable();

// configure whispersetting from appsettings.json
builder.Services.Configure<WhisperSetting>(builder.Configuration.GetSection("WhisperSetting"));

builder.Services.AddSingleton(sp =>
{
    var loader = sp.GetRequiredService<IPythonEnvironment>().Loader();

    var settings = sp.GetRequiredService<IOptions<WhisperSetting>>().Value;
    var modelSize = settings.ModelSize ?? "small";

    var model = loader.LoadModel(modelSize);
    return model;
});

builder.Services.AddSingleton(sp => sp.GetRequiredService<IPythonEnvironment>().Transcriber());

builder.Services.AddControllers();

// Add Swagger/OpenAPI services
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

var app = builder.Build();

// Enable Swagger UI in development
if (app.Environment.IsDevelopment())
{

}
app.UseSwagger();
app.UseSwaggerUI();

app.MapControllers();

await app.RunAsync();
