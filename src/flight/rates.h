#pragma once

#include "types.h"

namespace yardfpv {

// Configurator-style Betaflight rates, not CLI percents.
// rc_rate 1.0 is CLI rc_rate 100, super_rate 0.73 is CLI 73, expo 0.10 is CLI 10.
struct RateCurve {
	float rc_rate = 1.f;
	float super_rate = 0.7f;
	float expo = 0.f;
	float limit_dps = 1998.f;
};

// applyBetaflightRates, degrees per second. Does not apply the setpoint cap.
float betaflight_rate_dps(float stick, const RateCurve &curve);

// Same curve, then clamped to ±limit_dps (Betaflight processRcCommand).
float betaflight_setpoint_dps(float stick, const RateCurve &curve);

} // namespace yardfpv
