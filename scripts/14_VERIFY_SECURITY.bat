@echo off
cd /d "%~dp0.."
echo [%date% %time%] Running Security Verification Checks...
python -c "import pathlib,re; bad=[str(p) for p in pathlib.Path('lib').rglob('*.dart') if re.search(r'(sk-[A-Za-z0-9]{20,}|ghp_[A-Za-z0-9]{20,}|AIza[0-9A-Za-z-_]{35})', p.read_text(errors='ignore'))]; print('Secret scan:', 'FAIL ' + str(bad) if bad else 'PASS'); exit(1 if bad else 0)"
if errorlevel 1 exit /b 1
echo [%date% %time%] Security verification passed.
