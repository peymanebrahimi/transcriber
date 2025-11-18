import whisper

def load_model(model_size: str = "base") -> whisper:
    return whisper.load_model(model_size)