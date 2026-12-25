# RobRun Roblox — Procedural Map Builder & Luau Game Scripts

A **Roblox** game project combining a **Python** procedural `.rbxlx` map generator (`build_rbxlx.py`), an XML structure validator (`verify_rbxlx.py`), and modular **Luau** gameplay scripts (`src/`).

## Project Structure
- `map_builder/` & `build_rbxlx.py` — Programmatically generates Roblox Studio `.rbxlx` level geometry and obstacles.
- `verify_rbxlx.py` — Validates generated `.rbxlx` XML structure before opening in Roblox Studio.
- `src/` — Luau client/server gameplay scripts.

## Quick Start
```bash
python build_rbxlx.py
python verify_rbxlx.py
# Open RobRun.rbxlx in Roblox Studio
```

## Türkçe Özet
Python tabanlı otomatik Roblox harita üreticisi (`build_rbxlx.py`), doğrulayıcısı ve Luau oyun betikleri.

## License
MIT
