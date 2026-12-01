@echo off
setlocal
cd /d "%~dp0"
rem tags: folder-guard, music-only
rem must: runs only from a folder named music inside a folder named audio
for %%I in ("%~dp0.") do set "HERE=%%~nxI"
for %%I in ("%~dp0..") do set "UP=%%~nxI"
set "OK="
if /i "%HERE%"=="music" if /i "%UP%"=="audio" set "OK=1"
if not defined OK (
  echo This script splits every audio file in its own folder, so it only runs from audio\music.
  echo It is in: %~dp0
  echo Nothing was changed. Move it back to the mod's audio\music folder.
  pause
  exit /b 1
)
set "FF=ffmpeg"
where ffmpeg >nul 2>nul
if errorlevel 1 (
  if exist "%~dp0ffmpeg.exe" (
    set "FF=%~dp0ffmpeg.exe"
  ) else (
    echo ffmpeg.exe was not found. Put ffmpeg.exe in this folder or on your PATH.
    echo Download: https://ffmpeg.org/download.html ^(Windows builds^)
    pause
    exit /b 1
  )
)
if not exist chunks mkdir chunks
rem tags: split-songs, part-skip
rem must: files already named <song>.partNNN.<ext> are parts, never split again
for %%E in (mp3 ogg wav flac m4a opus) do (
  for %%F in (*.%%E) do (
    echo "%%~nF"| findstr /R "\.part[0-9][0-9][0-9].$" >nul
    if errorlevel 1 (
      if exist "chunks\%%~nF.part000.%%E" (
        echo Already split: "%%F"
      ) else (
        echo Splitting: "%%F"
        "%FF%" -hide_banner -loglevel error -i "%%F" -vn -c copy -f segment -segment_time 10 -reset_timestamps 1 "chunks\%%~nF.part%%03d.%%E"
      )
    )
  )
)
rem tags: eye-glow, music-envelope, chunk-env, ffmpeg-astats, eye_music_band, env-format
rem must: one .env per part file, beside it; sections #bass, #voice, #mix each hold RMS_level=<dB> lines (2 decimals), one per 40 ms
rem must: an .env without a #voice section, or in the long lavfi. format, is measured again
rem must: this file keeps CRLF line endings; call :label lookups need them
set "STATS=aresample=8000,asetnsamples=n=320:p=0,astats=metadata=1:reset=1:measure_perchannel=none,ametadata=mode=print:key=lavfi.astats.Overall.RMS_level"
set "RAW=%~dp0env_raw.tmp"
for %%D in (. chunks) do (
  for %%E in (mp3 ogg wav flac m4a opus) do (
    for %%F in ("%%D\*.part*.%%E") do (
      set "NEED=1"
      if exist "%%~fF.env" findstr /C:"#voice" "%%~fF.env" >nul && set "NEED="
      if exist "%%~fF.env" findstr /C:"lavfi." "%%~fF.env" >nul && set "NEED=1"
      if defined NEED call :measure "%%~fF"
    )
  )
)
if exist "%RAW%" del "%RAW%"
echo Done. Press the rescan key in game or restart it.
pause
exit /b 0

rem tags: env-measure, env-band, env-emit
:measure
echo Measuring for the eye glow: "%~nx1"
> "%~1.env" echo #bass
call :band "%~1" "lowpass=f=150,lowpass=f=150,"
>> "%~1.env" echo #voice
call :band "%~1" "highpass=f=250,highpass=f=250,lowpass=f=3500,lowpass=f=3500,"
>> "%~1.env" echo #mix
call :band "%~1" ""
exit /b 0

:band
"%FF%" -hide_banner -nostats -loglevel info -i "%~1" -vn -af "%~2%STATS%" -f null - 2>&1 | findstr /C:"RMS_level=" > "%RAW%"
for /f "usebackq tokens=5,6 delims==." %%V in ("%RAW%") do call :emit "%~1" "%%V" "%%W"
exit /b 0

:emit
set "FRAC=%~3"
>> "%~1.env" echo RMS_level=%~2.%FRAC:~0,2%
exit /b 0
