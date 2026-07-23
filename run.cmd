@echo off
REM Single-command launcher for Carify (MongoDB + Node backend + cloudflared).
REM Stops any prior instances, starts a fresh stack, runs the tunnel in the
REM foreground. Ctrl+C cleans everything up.
powershell -ExecutionPolicy Bypass -NoProfile -File "%~dp0run.ps1"
