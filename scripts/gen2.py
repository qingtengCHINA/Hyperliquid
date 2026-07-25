from pathlib import Path
R = Path(__file__).resolve().parent.parent / "Hyperliquid" / "Features" / "Learn"
R.mkdir(parents=True, exist_ok=True)
def w(name, text):
    (R / name).write_text(text, encoding="utf-8")
    print(name, (R / name).stat().st_size)
