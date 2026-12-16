#include "flight_model.h"
#include "preset.h"
#include "rates.h"

#include <cmath>
#include <cstdlib>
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
	model.spool_motors();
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
	model.spool_motors();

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

yardfpv::DroneParams load_or_die(const std::string &path) {
	const std::string text = read_file(path);
	if (text.empty()) {
		std::fprintf(stderr, "could not read %s\n", path.c_str());
		std::exit(1);
	}
	yardfpv::DroneParams params;
	std::string error;
	if (!yardfpv::load_drone_params_json(text, params, error)) {
		std::fprintf(stderr, "json %s: %s\n", path.c_str(), error.c_str());
		std::exit(1);
	}
	return params;
}

void test_preset_hover(const yardfpv::DroneParams &params) {
	using namespace yardfpv;
	FlightModel model;
	model.set_params(params);
	model.reset({0.f, 6.f, 0.f}, Quat::identity());
	model.set_sticks(0.f, 0.f, 0.f, params.hover_throttle());
	model.spool_motors();
	for (int i = 0; i < 180; ++i) {
		model.advance(1.f / 60.f);
	}
	const float dy = std::fabs(model.position().y - 6.f);
	const float vy = std::fabs(model.velocity().y);
	std::printf("hover %-16s y=%.4f dy=%.4f vy=%.4f thr=%.4f\n", params.name.c_str(), model.position().y, dy, vy, params.hover_throttle());
	CHECK(model.position().is_finite());
	CHECK(dy < 0.08f);
	CHECK(vy < 0.15f);
	CHECK(!model.upset());
}

float measure_top_speed(const yardfpv::DroneParams &params) {
	using namespace yardfpv;
	const float thrust = 4.f * params.max_thrust_per_motor;
	const float weight = params.mass * kGravity;
	float cos_t = weight / thrust;
	if (cos_t < 0.2f) {
		cos_t = 0.2f;
	}
	if (cos_t > 0.92f) {
		cos_t = 0.92f;
	}
	const float theta = std::acos(cos_t);
	const Quat level = Quat::from_rotvec({-theta, 0.f, 0.f});
	FlightModel model;
	model.set_params(params);
	model.reset({0.f, 40.f, 0.f}, level);
	model.set_sticks(0.f, 0.f, 0.f, 1.f);
	model.spool_motors();
	float sum = 0.f;
	int samples = 0;
	const int frames = 12 * 60;
	const int tail = 2 * 60;
	for (int i = 0; i < frames; ++i) {
		model.hold_orientation(level);
		model.advance(1.f / 60.f);
		if (i >= frames - tail) {
			const Vec3 v = model.velocity();
			sum += std::sqrt(v.x * v.x + v.z * v.z);
			++samples;
		}
	}
	const float speed = sum / static_cast<float>(samples);
	const float twr = thrust / weight;
	std::printf("topspeed %-16s v=%.2f m/s twr=%.2f mass=%.3f hover=%.3f\n", params.name.c_str(), speed, twr, params.mass, params.hover_throttle());
	CHECK(model.velocity().is_finite());
	CHECK(speed > 5.f);
	return speed;
}

float coast_half_time(const yardfpv::DroneParams &params) {
	using namespace yardfpv;
	FlightModel model;
	model.set_params(params);
	model.reset({0.f, 30.f, 0.f}, Quat::identity());
	model.set_sticks(0.f, 0.f, 0.f, 0.f);
	model.set_world_velocity({0.f, 0.f, -16.f});
	const int limit = 8 * 60;
	for (int i = 0; i < limit; ++i) {
		model.hold_orientation(Quat::identity());
		model.advance(1.f / 60.f);
		const float speed = std::fabs(model.velocity().z);
		if (speed < 8.f) {
			return static_cast<float>(i + 1) / 60.f;
		}
	}
	return 8.f;
}

struct WashRun {
	float vy = 0.f;
	float omega = 0.f;
};

WashRun run_wash(const yardfpv::DroneParams &params, const yardfpv::Quat &orient, const yardfpv::Vec3 &velocity) {
	using namespace yardfpv;
	FlightModel model;
	model.set_params(params);
	model.reset({0.f, 50.f, 0.f}, orient);
	model.set_sticks(0.f, 0.f, 0.f, params.hover_throttle());
	model.spool_motors();
	model.set_world_velocity(velocity);
	float sum = 0.f;
	int samples = 0;
	const int frames = 72;
	const int tail = 30;
	for (int i = 0; i < frames; ++i) {
		model.advance(1.f / 60.f);
		if (i >= frames - tail) {
			sum += model.angular_velocity().length();
			++samples;
		}
	}
	WashRun run;
	run.vy = model.velocity().y;
	run.omega = sum / static_cast<float>(samples);
	return run;
}

void test_prop_wash(const yardfpv::DroneParams &params) {
	using namespace yardfpv;
	const WashRun dive = run_wash(params, Quat::identity(), {0.f, -14.f, 0.f});
	const WashRun climb = run_wash(params, Quat::identity(), {0.f, 14.f, 0.f});
	const WashRun slide = run_wash(params, Quat::identity(), {16.f, -14.f, 0.f});
	const Quat pitched = Quat::from_rotvec({-1.15f, 0.f, 0.f});
	const WashRun nose = run_wash(params, pitched, {0.f, -8.f, -14.f});
	std::printf(
			"wash %s dive_w=%.3f climb_w=%.3f slide_w=%.3f nose_w=%.3f dive_vy=%.2f slide_vy=%.2f\n",
			params.name.c_str(), dive.omega, climb.omega, slide.omega, nose.omega, dive.vy, slide.vy);
	CHECK(dive.omega > climb.omega * 2.f);
	CHECK(dive.omega > slide.omega * 2.f);
	CHECK(dive.omega > nose.omega * 2.f);
	CHECK(climb.omega < 1.2f);
	CHECK(dive.vy < slide.vy - 0.4f);
}

void test_motor_lag(const yardfpv::DroneParams &params) {
	using namespace yardfpv;
	FlightModel model;
	model.set_params(params);
	model.reset({0.f, 5.f, 0.f}, Quat::identity());
	model.set_sticks(0.f, 0.f, 0.f, 1.f);
	model.advance(0.05f);
	float rpm = 0.f;
	for (int i = 0; i < 4; ++i) {
		rpm += model.motor(i);
	}
	rpm *= 0.25f;
	std::printf("spool up rpm=%.3f\n", rpm);
	CHECK(rpm > 0.35f);
	CHECK(rpm < 0.75f);
	model.set_sticks(0.f, 0.f, 0.f, 0.f);
	model.advance(0.05f);
	float down = 0.f;
	for (int i = 0; i < 4; ++i) {
		down += model.motor(i);
	}
	down *= 0.25f;
	std::printf("spool down rpm=%.3f from %.3f\n", down, rpm);
	// Spool-down is slower than spool-up, so more RPM remains than a matched tau.
	CHECK(down > rpm * 0.52f);
	CHECK(down < rpm * 0.80f);
}

void test_ordering() {
	using namespace yardfpv;
	const DroneParams whoop = load_or_die("game/config/whoop_75.json");
	const DroneParams inch3 = load_or_die("game/config/3inch.json");
	const DroneParams inch5 = load_or_die("game/config/5inch_freestyle.json");
	CHECK(whoop.mass > 0.020f && whoop.mass < 0.030f);
	CHECK(inch3.mass > whoop.mass);
	CHECK(inch5.mass > inch3.mass);
	test_preset_hover(whoop);
	test_preset_hover(inch3);
	test_preset_hover(inch5);
	const float v_whoop = measure_top_speed(whoop);
	const float v3 = measure_top_speed(inch3);
	const float v5 = measure_top_speed(inch5);
	CHECK(v5 > v3 + 3.f);
	CHECK(v3 > v_whoop + 3.f);
	const float t_whoop = coast_half_time(whoop);
	const float t3 = coast_half_time(inch3);
	const float t5 = coast_half_time(inch5);
	std::printf("coast half whoop=%.2fs 3in=%.2fs 5in=%.2fs\n", t_whoop, t3, t5);
	CHECK(t_whoop < t3);
	CHECK(t3 < t5);
	test_prop_wash(inch5);
	test_prop_wash(whoop);
	test_motor_lag(inch5);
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
	CHECK_NEAR(loaded.motor_spool_up_s, defaults.motor_spool_up_s, 1e-5);
	CHECK_NEAR(loaded.drag_vertical, defaults.drag_vertical, 1e-5);
	CHECK_NEAR(loaded.wash_thrust_loss, defaults.wash_thrust_loss, 1e-5);
	const float linear = loaded.mass * kGravity / (4.f * loaded.max_thrust_per_motor);
	CHECK_NEAR(loaded.hover_throttle(), std::sqrt(linear), 1e-5);
	CHECK(loaded.hover_throttle() > 0.35f && loaded.hover_throttle() < 0.45f);
}

void test_rate_override() {
	yardfpv::FlightModel flight;
	flight.set_params(yardfpv::default_drone_params());
	const float before = flight.full_stick_rate_dps(0);
	flight.set_rate_curve(0, 1.f, 0.90f, 0.f);
	const float after = flight.full_stick_rate_dps(0);
	std::printf("rate override before=%.1f after=%.1f\n", before, after);
	CHECK(after > before + 50.f);
	CHECK_NEAR(after, yardfpv::betaflight_setpoint_dps(1.f, yardfpv::RateCurve{1.f, 0.90f, 0.f, 1998.f}), 0.1f);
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
	test_ordering();
	test_rate_override();

	if (g_failed != 0) {
		std::fprintf(stderr, "%d checks failed\n", g_failed);
		return 1;
	}
	std::printf("flight model checks passed\n");
	return 0;
}
