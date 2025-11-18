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
        dynamic result = transcriber.Transcribe(model, request.VideoPath);

        return Ok(new { text = result });
    }
}
