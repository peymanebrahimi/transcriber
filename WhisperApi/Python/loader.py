# loader.py
from faster_whisper import WhisperModel

def load_model(model_size: str = "base") -> WhisperModel:
    """
    Loads the faster-whisper model optimized for CPU inference.

    Args:
        model_size: The Whisper model size (e.g., 'base', 'small', 'medium').
    
    Returns:
        A loaded WhisperModel instance.
    """
    # CRITICAL FOR CPU EFFICIENCY: 
    # 1. device="cpu": Enforces CPU-only execution (forgetting about GPU).
    # 2. compute_type="int8": Uses integer quantization for the fastest CPU speed and lowest memory usage.
    print(f"Loading faster-whisper model '{model_size}' for CPU/INT8 inference.")
    
    # faster-whisper automatically handles model downloading and caching.
    model = WhisperModel(
        model_size, 
        device="cpu", 
        compute_type="int8"
    )
    return model