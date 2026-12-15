#include "rates.h"

namespace yardfpv {

namespace {

constexpr float kRcRateIncremental = 14.54f;

} // namespace

float betaflight_rate_dps(float stick, const RateCurve &curve) {
	stick = clampf(stick, -1.f, 1.f);
	const float stick_abs = std::fabs(stick);

	// Expo uses the pre-super-rate stick. Super rate uses the original |stick|,
	// not the shaped value. Current Betaflight (fc/rc.c, applyBetaflightRates):
	//   shaped = stick * |stick|^3 * expo + stick * (1 - expo)
	//   rc = rc_rate; if rc > 2: rc += 14.54 * (rc - 2)
	//   rate = 200 * rc * shaped / clamp(1 - |stick| * super_rate, 0.01, 1)
	float shaped = stick;
	if (curve.expo != 0.f) {
		const float expo = curve.expo;
		const float cube = stick_abs * stick_abs * stick_abs;
		shaped = stick * cube * expo + stick * (1.f - expo);
	}

	float rc = curve.rc_rate;
	if (rc > 2.f) {
		rc += kRcRateIncremental * (rc - 2.f);
	}

	float angle = 200.f * rc * shaped;
	if (curve.super_rate != 0.f) {
		const float denom = clampf(1.f - stick_abs * curve.super_rate, 0.01f, 1.f);
		angle *= 1.f / denom;
	}
	return angle;
}

float betaflight_setpoint_dps(float stick, const RateCurve &curve) {
	const float rate = betaflight_rate_dps(stick, curve);
	float limit = curve.limit_dps;
	if (!(limit > 0.f)) {
		limit = 1998.f;
	}
	return clampf(rate, -limit, limit);
}

} // namespace yardfpv
