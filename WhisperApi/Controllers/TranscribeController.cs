using Microsoft.AspNetCore.Mvc;
using CSnakes.Runtime;
using WhisperApi.Models;
using CSnakes.Runtime.Python;

namespace WhisperApi.Controllers;

[ApiController]
[Route("api/[controller]")]
public class TranscribeController(PyObject model, ITranscriber transcriber) : ControllerBase
{
    [HttpPost]
    public IActionResult Post([FromBody] TranscribeRequest request)
    {
        // using var py = new PyRuntime();

        // // Add Python folder to sys.path
        // py.Exec("import sys");
        // py.Exec("sys.path.append('/app/Python')");

        // // Import your Python module
        // dynamic transcribeModule = py.Import("transcribe");

        // Call the Python function
        dynamic result = transcriber.Transcribe(model, request.VideoPath);

        return Ok(new { text = result });
    }
}
