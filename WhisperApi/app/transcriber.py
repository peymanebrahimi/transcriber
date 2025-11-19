# transcriber.py
# You would call the load_model function from loader.py in your main application logic

def transcribe(model: any, video_path: str) -> str:
    """
    Performs transcription on the video file path.
    
    Args:
        model: A loaded faster_whisper.WhisperModel instance.
        video_path: The path to the video file.
        
    Returns:
        The full transcribed text as a single string.
    """
    print(f"Starting transcription for video: {video_path}")
    
    # faster-whisper automatically calls the ffmpeg binary (which is on the PATH)
    # to extract the audio stream from the video file.
    segments, info = model.transcribe(
        video_path, 
        beam_size=5,
        vad_filter=True, # Improves accuracy by filtering silent segments
        # Add a placeholder for a specific language if known, e.g., language="en"
    )
    
    # Combine all segments into a single block of text
    full_transcript_text = " ".join([segment.text.strip() for segment in segments])
    
    print(f"Transcription finished. Detected language: {info.language}")
    return full_transcript_text.strip()