using Microsoft.AspNetCore.Mvc;
using CSnakes.Runtime;
using CSnakes.Runtime.Python;

namespace WhisperApi.Controllers;

[ApiController]
[Route("api/[controller]")]
public class TranscribeController(PyObject model, ITranscriber transcriber) : ControllerBase
{
    private readonly string _uploadPath = "/tmp/uploads";

    [HttpPost("upload")]
    public async Task<IActionResult> Post([FromForm] IFormFile videoFile)
    {
        if (videoFile == null || videoFile.Length == 0)
        {
            return BadRequest(new { error = "No file uploaded or file is empty." });
        }

        // 1. Create the internal directory if it doesn't exist
        Directory.CreateDirectory(_uploadPath);

        // 2. Define the internal path where the file will be saved
        var internalFilePath = Path.Combine(_uploadPath, videoFile.FileName);

        // 3. Save the uploaded file to the container's temporary storage
        using var stream = new FileStream(internalFilePath, FileMode.Create);
        await videoFile.CopyToAsync(stream);

        try
        {
            // 4. Pass the internal container path to the Python transcriber
            dynamic result = transcriber.Transcribe(model, internalFilePath);

            return Ok(new { text = result });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new { error = "Transcription failed.", details = ex.Message });
        }
        finally
        {
            // 5. Ensure cleanup even on error
            if (System.IO.File.Exists(internalFilePath))
            {
                System.IO.File.Delete(internalFilePath);
            }
        }
    }
}
