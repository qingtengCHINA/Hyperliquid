from pathlib import Path
R = Path(__file__).resolve().parent.parent / 'Hyperliquid' / 'Features' / 'Learn'
R.mkdir(parents=True, exist_ok=True)
M = R / 'LearnModels.swift'
M.write_text('''
