#include "flight_model.h"
#include "preset.h"
#include "rates.h"

#include <cmath>
#include <cstdio>
#include <fstream>
#include <sstream>
#include <string>

namespace {

int g_failed = 0;

void check(bool ok, const char *expr, const char *file, int line) {
	if (!ok) {
		std::fprintf(stderr, "FAIL %s:%d: %s\n", file, line, expr);
		++g_failed;
	}
}

void check_near(double a, double b, double eps, const char *ea, const char *eb, const char *file, int line) {
	if (!(std::fabs(a - b) <= eps)) {
		std::fprintf(stderr, "FAIL %s:%d: %s (%g) vs %s (%g) eps %g\n", file, line, ea, a, eb, b, eps);
		++g_failed;
	}
}

#define CHECK(cond) check((cond), #cond, __FILE__, __LINE__)
#define CHECK_NEAR(a, b, eps) check_near((a), (b), (eps), #a, #b, __FILE__, __LINE__)

std::string read_file(const std::string &path) {
	std::ifstream in(path);
	std::stringstream buffer;
	buffer << in.rdbuf();
	if (!in && buffer.str().empty()) {
		return {};
	}
	return buffer.str();
}

void test_rates() {
	using namespace yardfpv;
	RateCurve plain{1.f, 0.f, 0.f, 1998.f};
	CHECK_NEAR(betaflight_rate_dps(0.f, plain), 0.0, 1e-4);
	CHECK_NEAR(betaflight_rate_dps(0.5, plain), 100.0, 1e-3);
	CHECK_NEAR(betaflight_rate_dps(1.f, plain), 200.0, 1e-3);
	CHECK_NEAR(betaflight_rate_dps(-1.f, plain), -200.0, 1e-3);

	RateCurve expo{1.f, 0.f, 1.f, 1998.f};
	CHECK_NEAR(betaflight_rate_dps(0.5, expo), 12.5, 1e-3);
	CHECK_NEAR(betaflight_rate_dps(1.f, expo), 200.0, 1e-3);
	CHECK_NEAR(betaflight_rate_dps(-0.5, expo), -12.5, 1e-3);

	RateCurve freestyle{1.f, 0.73f, 0.10f, 1998.f};
	CHECK_NEAR(betaflight_rate_dps(1.f, freestyle), 200.0 / 0.27, 1e-2);
	CHECK_NEAR(betaflight_rate_dps(-1.f, freestyle), -200.0 / 0.27, 1e-2);
	// Expo does not move the full-stick endpoint.
	RateCurve no_expo = freestyle;
	no_expo.expo = 0.f;
	CHECK_NEAR(betaflight_rate_dps(1.f, freestyle), betaflight_rate_dps(1.f, no_expo), 1e-3);

	// Super rate uses the original stick magnitude, not the post-expo value.
	RateCurve mid{1.f, 0.5f, 1.f, 1998.f};
	CHECK_NEAR(betaflight_rate_dps(0.5, mid), 200.0 * 0.0625 * (1.0 / 0.75), 1e-2);

	RateCurve high_rc{2.5f, 0.f, 0.f, 5000.f};
	CHECK_NEAR(betaflight_rate_dps(1.f, high_rc), 200.0 * (2.5 + 14.54 * 0.5), 1e-2);

	RateCurve saturated{1.f, 1.f, 0.f, 1998.f};
	CHECK(betaflight_rate_dps(1.f, saturated) > 1998.f);
	CHECK_NEAR(betaflight_setpoint_dps(1.f, saturated), 1998.0, 1e-3);

	RateCurve yaw{1.f, 0.70f, 0.f, 1998.f};
	CHECK_NEAR(betaflight_setpoint_dps(1.f, yaw), 200.0 / 0.30, 1e-2);
}

void test_mix_and_hover_wrench(const yardfpv::DroneParams &params) {
	using namespace yardfpv;
	float motors[4];
	mix_motors(params, params.hover_throttle(), 0.f, 0.f, 0.f, motors);
	for (float motor : motors) {
		CHECK_NEAR(motor, params.hover_throttle(), 1e-5);
	}
	BodyWrench wrench = motors_wrench(params, motors);
	CHECK_NEAR(wrench.force.y, params.mass * kGravity, 1e-3);
	CHECK_NEAR(wrench.torque.x, 0.0, 1e-4);
	CHECK_NEAR(wrench.torque.y, 0.0, 1e-4);
	CHECK_NEAR(wrench.torque.z, 0.0, 1e-4);

	mix_motors(params, 0.2f, 0.25f, 0.f, 0.f, motors);
	wrench = motors_wrench(params, motors);
	CHECK(wrench.torque.x > 0.05f);
	CHECK(std::fabs(wrench.torque.y) < 0.02f);
	CHECK(std::fabs(wrench.torque.z) < 0.02f);

	mix_motors(params, 0.2f, 0.f, 0.25f, 0.f, motors);
	wrench = motors_wrench(params, motors);
	CHECK(wrench.torque.y > 0.005f);

	mix_motors(params, 0.2f, 0.f, 0.f, 0.25f, motors);
	wrench = motors_wrench(params, motors);
	CHECK(wrench.torque.z > 0.05f);

	float shifted[4] = {-0.2f, 0.1f, 0.1f, 0.1f};
	desaturate_motors(shifted);
	CHECK_NEAR(shifted[0], 0.0, 1e-5);
	CHECK(shifted[1] >= 0.f && shifted[1] <= 1.f);
}

void test_quaternion() {
	using namespace yardfpv;
	// +90 deg about +Y is right-handed, matching Godot: +X rotates toward -Z.
	Quat q = Quat::from_rotvec({0.f, kPi * 0.5f, 0.f});
	Vec3 turned = rotate(q, {1.f, 0.f, 0.f});
	CHECK_NEAR(turned.x, 0.0, 1e-5);
	CHECK_NEAR(turned.y, 0.0, 1e-5);
	CHECK_NEAR(turned.z, -1.0, 1e-5);
}

void test_fall_and_hover(const yardfpv::DroneParams &params) {
	using namespace yardfpv;
	FlightModel model;
	model.set_params(params);
	model.reset({0.f, 10.f, 0.f}, Quat::identity());
	model.set_sticks(0.f, 0.f, 0.f, 0.f);
	const int fall_frames = 30;
	for (int i = 0; i < fall_frames; ++i) {
		model.advance(1.f / 60.f);
	}
	const float drop = 10.f - model.position().y;
	const float vacuum = 0.5f * kGravity * 0.5f * 0.5f;
	CHECK(drop > vacuum * 0.85f);
	CHECK(drop < vacuum * 1.02f);
	CHECK(model.velocity().y < -3.f);

	model.reset({0.f, 2.f, 0.f}, Quat::identity());
	model.set_sticks(0.f, 0.f, 0.f, params.hover_throttle());
	for (int i = 0; i < 180; ++i) {
		model.advance(1.f / 60.f);
	}
	CHECK_NEAR(model.position().y, 2.0, 0.05);
	CHECK(std::fabs(model.velocity().y) < 0.1f);
	CHECK(!model.upset());
	std::printf("hover y=%.5f vy=%.5f throttle=%.5f\n", model.position().y, model.velocity().y, params.hover_throttle());
}

struct RateWindow {
	float average = 0.f;
	float min_rate = 0.f;
	float max_rate = 0.f;
	float cross = 0.f;
	float altitude = 0.f;
};

RateWindow track_axis(const yardfpv::DroneParams &params, int axis) {
	using namespace yardfpv;
	FlightModel model;
	model.set_params(params);
	model.reset({0.f, 30.f, 0.f}, Quat::identity());
	const float hover = params.hover_throttle();
	const float stick_roll = axis == 0 ? 1.f : 0.f;
	const float stick_pitch = axis == 1 ? 1.f : 0.f;
	const float stick_yaw = axis == 2 ? 1.f : 0.f;
	model.set_sticks(stick_roll, stick_pitch, stick_yaw, hover);

	const int total = 90;
	const int tail = 24;
	float sum = 0.f;
	float cross = 0.f;
	float min_rate = 1.0e9f;
	float max_rate = -1.0e9f;
	int samples = 0;
	for (int frame = 0; frame < total; ++frame) {
		model.advance(1.f / 60.f);
		if (frame >= total - tail) {
			const Vec3 rate = model.pilot_rates_deg();
			float value = rate.x;
			float other = std::fabs(rate.y) + std::fabs(rate.z);
			if (axis == 1) {
				// +pitch stick commands nose down, which is negative nose-up rate.
				value = -rate.y;
				other = std::fabs(rate.x) + std::fabs(rate.z);
			} else if (axis == 2) {
				value = rate.z;
				other = std::fabs(rate.x) + std::fabs(rate.y);
			}
			sum += value;
			cross += other;
			if (value < min_rate) {
				min_rate = value;
			}
			if (value > max_rate) {
				max_rate = value;
			}
			++samples;
		}
	}
	RateWindow window;
	window.average = sum / static_cast<float>(samples);
	window.min_rate = min_rate;
	window.max_rate = max_rate;
	window.cross = cross / static_cast<float>(samples);
	window.altitude = model.position().y;
	return window;
}

void test_rate_tracking(const yardfpv::DroneParams &params) {
	using namespace yardfpv;
	const char *names[3] = {"roll", "pitch", "yaw"};
	const RateCurve curves[3] = {params.roll, params.pitch, params.yaw};
	for (int axis = 0; axis < 3; ++axis) {
		const float expected = betaflight_setpoint_dps(1.f, curves[axis]);
		const RateWindow window = track_axis(params, axis);
		const float err = std::fabs(window.average - expected) / expected;
		std::printf(
				"%s rate avg=%.2f min=%.2f max=%.2f expected=%.2f err=%.4f cross=%.2f\n",
				names[axis], window.average, window.min_rate, window.max_rate, expected, err, window.cross);
		CHECK(err < 0.08f);
		CHECK(std::fabs(window.min_rate - expected) / expected < 0.15f);
		CHECK(std::fabs(window.max_rate - expected) / expected < 0.15f);
		CHECK(window.cross < 40.f);
	}
}

void test_impact(const yardfpv::DroneParams &params) {
	using namespace yardfpv;
	FlightModel model;
	model.set_params(params);
	model.reset({0.f, 2.f, 0.f}, Quat::identity());
	model.set_world_velocity({0.f, -8.f, 0.f});
	model.apply_impact({0.f, 1.f, 0.f}, 8.f);
	CHECK(model.velocity().y > 1.f);
	CHECK_NEAR(model.velocity().y, 8.0 * params.restitution, 0.05);
	CHECK(model.angular_velocity().length() > 1.f);
	CHECK(model.upset());
	const float bounced = model.velocity().y;
	model.apply_impact({0.f, 1.f, 0.f}, 8.f);
	CHECK_NEAR(model.velocity().y, bounced, 1e-4);
}

void test_defaults_match(const yardfpv::DroneParams &loaded) {
	using namespace yardfpv;
	const DroneParams defaults = default_drone_params();
	CHECK_NEAR(loaded.mass, defaults.mass, 1e-5);
	CHECK_NEAR(loaded.inertia_x, defaults.inertia_x, 1e-6);
	CHECK_NEAR(loaded.inertia_y, defaults.inertia_y, 1e-6);
	CHECK_NEAR(loaded.inertia_z, defaults.inertia_z, 1e-6);
	CHECK_NEAR(loaded.arm_m, defaults.arm_m, 1e-6);
	CHECK_NEAR(loaded.max_thrust_per_motor, defaults.max_thrust_per_motor, 1e-5);
	CHECK_NEAR(loaded.roll.rc_rate, defaults.roll.rc_rate, 1e-5);
	CHECK_NEAR(loaded.roll.super_rate, defaults.roll.super_rate, 1e-5);
	CHECK_NEAR(loaded.roll.expo, defaults.roll.expo, 1e-5);
	CHECK_NEAR(loaded.yaw.super_rate, defaults.yaw.super_rate, 1e-5);
	CHECK_NEAR(loaded.pid_roll.kp, defaults.pid_roll.kp, 1e-5);
	CHECK_NEAR(loaded.pid_yaw.kp, defaults.pid_yaw.kp, 1e-5);
	CHECK_NEAR(loaded.pid_yaw.ki, defaults.pid_yaw.ki, 1e-5);
	CHECK_NEAR(loaded.physics_hz, 1000.0, 1e-3);
	CHECK(loaded.hover_throttle() > 0.12f && loaded.hover_throttle() < 0.20f);
}

} // namespace

int main(int argc, char **argv) {
	const char *path = argc > 1 ? argv[1] : "game/config/5inch_freestyle.json";
	const std::string text = read_file(path);
	if (text.empty()) {
		std::fprintf(stderr, "could not read %s\n", path);
		return 1;
	}
	yardfpv::DroneParams params;
	std::string error;
	if (!yardfpv::load_drone_params_json(text, params, error)) {
		std::fprintf(stderr, "json: %s\n", error.c_str());
		return 1;
	}

	test_rates();
	test_quaternion();
	test_defaults_match(params);
	test_mix_and_hover_wrench(params);
	test_fall_and_hover(params);
	test_rate_tracking(params);
	test_impact(params);

	if (g_failed != 0) {
		std::fprintf(stderr, "%d checks failed\n", g_failed);
		return 1;
	}
	std::printf("flight model checks passed\n");
	return 0;
}
