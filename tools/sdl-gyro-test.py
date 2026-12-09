#!/usr/bin/env python3
"""Act I — check that SDL3 (as used by Moonlight) sees controllers' motion sensors.
Run inside the Moonlight sandbox:
  flatpak run --command=python3 com.moonlight_stream.Moonlight - < tools/sdl-gyro-test.py
"""
import ctypes, math, time
sdl = ctypes.CDLL("libSDL3.so.0")
SDL_INIT_GAMEPAD = 0x00002000
SENSOR_ACCEL, SENSOR_GYRO = 1, 2
sdl.SDL_Init.argtypes = [ctypes.c_uint32]; sdl.SDL_Init.restype = ctypes.c_bool
sdl.SDL_GetGamepads.restype = ctypes.POINTER(ctypes.c_uint32)
sdl.SDL_GetGamepads.argtypes = [ctypes.POINTER(ctypes.c_int)]
sdl.SDL_OpenGamepad.restype = ctypes.c_void_p; sdl.SDL_OpenGamepad.argtypes = [ctypes.c_uint32]
for f in ("SDL_GetGamepadName", "SDL_GetGamepadPath"):
    getattr(sdl, f).restype = ctypes.c_char_p; getattr(sdl, f).argtypes = [ctypes.c_void_p]
sdl.SDL_GamepadHasSensor.argtypes = [ctypes.c_void_p, ctypes.c_int]; sdl.SDL_GamepadHasSensor.restype = ctypes.c_bool
sdl.SDL_SetGamepadSensorEnabled.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_bool]
sdl.SDL_GetGamepadSensorDataRate.argtypes = [ctypes.c_void_p, ctypes.c_int]; sdl.SDL_GetGamepadSensorDataRate.restype = ctypes.c_float
sdl.SDL_GetGamepadSensorData.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.POINTER(ctypes.c_float), ctypes.c_int]
sdl.SDL_GetError.restype = ctypes.c_char_p

if not sdl.SDL_Init(SDL_INIT_GAMEPAD):
    raise SystemExit("SDL_Init failed: %s" % sdl.SDL_GetError())
time.sleep(1.0)
n = ctypes.c_int(0)
ids = sdl.SDL_GetGamepads(ctypes.byref(n))
print("gamepads:", n.value)
for i in range(n.value):
    gp = sdl.SDL_OpenGamepad(ids[i])
    print(f"- {sdl.SDL_GetGamepadName(gp).decode()}  path={(sdl.SDL_GetGamepadPath(gp) or b'').decode()}")
    for st, label in ((SENSOR_GYRO, "gyro"), (SENSOR_ACCEL, "accel")):
        has = sdl.SDL_GamepadHasSensor(gp, st)
        if has: sdl.SDL_SetGamepadSensorEnabled(gp, st, True)
        print(f"  {label}: {'yes' if has else 'NO'}" + (f" @ {sdl.SDL_GetGamepadSensorDataRate(gp, st):.0f} Hz" if has else ""))
    buf = (ctypes.c_float * 3)()
    peak = {"gyro": 0.0, "accel": 0.0}
    t_end = time.time() + 5
    while time.time() < t_end:
        sdl.SDL_UpdateGamepads()
        for st, label in ((SENSOR_GYRO, "gyro"), (SENSOR_ACCEL, "accel")):
            if sdl.SDL_GetGamepadSensorData(gp, st, buf, 3):
                peak[label] = max(peak[label], math.sqrt(sum(v * v for v in buf)))
        time.sleep(0.01)
    print(f"  peak |gyro| = {peak['gyro']:.2f} rad/s   peak |accel| = {peak['accel']:.2f} m/s²")
