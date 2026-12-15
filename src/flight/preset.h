#pragma once

#include "rates.h"

#include <string>

namespace yardfpv {

struct PidGains {
	float kp = 0.05f;
	float ki = 0.4f;
	float kd = 0.f;
	float i_limit = 0.3f;
};

// 5-inch freestyle defaults. Keep in sync with game/config/5inch_freestyle.json.
struct DroneParams {
	std::string name = "5inch_freestyle";
	float mass = 0.58f;
	// Diagonal inertia in Godot body axes: X pitch, Y yaw, Z roll.
	float inertia_x = 0.0016f;
	float inertia_y = 0.0024f;
	float inertia_z = 0.0014f;
	float arm_m = 0.078f;
	float max_thrust_per_motor = 9.25f;
	float yaw_torque_per_newton = 0.015f;
	float linear_drag = 0.12f;
	float angular_drag = 0.004f;
	float restitution = 0.4f;
	float physics_hz = 1000.f;
	float impact_min_speed = 2.f;
	float impact_spin_per_mps = 0.9f;
	float impact_max_spin = 16.f;
	float tumble_s = 0.35f;
	float recover_s = 0.25f;
	float impact_cooldown_s = 0.2f;
	RateCurve roll{};
	RateCurve pitch{};
	RateCurve yaw{};
	PidGains pid_roll{};
	PidGains pid_pitch{};
	PidGains pid_yaw{};

	float hover_throttle() const {
		const float total = 4.f * max_thrust_per_motor;
		if (total <= 1.0e-4f) {
			return 0.f;
		}
		return mass * kGravity / total;
	}
};

DroneParams default_drone_params();

// One-level-friendly JSON object parser for the preset file. Returns false and
// writes a short reason to error. Does not throw.
bool load_drone_params_json(const std::string &json, DroneParams &out, std::string &error);

} // namespace yardfpv
