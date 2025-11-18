import whisper

# import json
# import sys
# import os


# def transcribe(video_path: str, model_size: str = "base") -> str:

#     model = whisper.load_model(model_size)
#     result = model.transcribe(video_path)
#     return json.dumps(result["text"], indent=2)


def transcribe(model: any, video_path: str) -> str:
    result = model.transcribe(video_path)
    return result["text"]


# if len(sys.argv) < 2:
#     print("Usage: python transcribe.py <video_file_path>")
#     sys.exit(1)

# video_path = sys.argv[1]
# #model_size = sys.argv[2] if len(sys.argv) > 2 else "base"  # default to "base"
# model_size = os.getenv("MODEL_SIZE", "base")

# #The larger the model, the bigger the download:
# #tiny → ~75 MB
# #base → ~140 MB
# #small → ~460 MB
# #medium → ~1.4 GB
# #large → ~2.9 GB
# model = whisper.load_model(model_size)  # choose: tiny, base, small, medium, large
# result = model.transcribe(video_path)

# resultjson = json.dumps(result, indent=2)
# print(resultjson)
# print("\nTranscription:\n")
# print(result["text"])
