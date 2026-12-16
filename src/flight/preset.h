#pragma once

#include "rates.h"

#include <cmath>
#include <string>

namespace yardfpv {

struct PidGains {
	float kp = 0.05f;
	float ki = 0.4f;
	float kd = 0.f;
	float i_limit = 0.3f;
};

// 5-inch freestyle defaults. Keep in sync with game/config/5inch_freestyle.json.
// Thrust is quadratic in RPM, and RPM tracks the motor command, so the stick
// that hovers is sqrt(weight / max_total_thrust), not the linear fraction.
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
	// Body-frame drag. Quadratic terms are N/(m/s)^2. linear_drag is N/(m/s).
	float linear_drag = 0.06f;
	float drag_forward = 0.012f;
	float drag_side = 0.020f;
	float drag_vertical = 0.018f;
	float angular_drag = 0.004f;
	float restitution = 0.4f;
	float physics_hz = 1000.f;
	float motor_spool_up_s = 0.065f;
	float motor_spool_down_s = 0.095f;
	// Prop angular momentum about body +Y at rpm fraction 1, per +spin motor.
	float prop_gyro = 0.0035f;
	float wash_min_descent = 3.0f;
	float wash_descent_scale = 10.f;
	float wash_lateral_max = 7.0f;
	float wash_thrust_loss = 0.34f;
	float wash_torque = 0.064f;
	float wash_freq_hz = 8.0f;
	float turbulence_accel = 0.12f;
	float turbulence_rate = 0.35f;
	float turbulence_tau_s = 0.28f;
	float turbulence_hold_s = 0.40f;
	float ground_boost_height_m = 1.0f;
	float ground_turbulence_gain = 2.5f;
	float ground_effect_height_m = 0.60f;
	float ground_effect_boost = 0.15f;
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

	// Pilot throttle (0..1) that hovers once the props have spooled.
	float hover_throttle() const {
		const float total = 4.f * max_thrust_per_motor;
		if (!(total > 1.0e-4f) || !(mass > 0.f)) {
			return 0.f;
		}
		const float fraction = mass * kGravity / total;
		if (fraction >= 1.f) {
			return 1.f;
		}
		if (fraction <= 0.f) {
			return 0.f;
		}
		return std::sqrt(fraction);
	}
};

DroneParams default_drone_params();

// One-level-friendly JSON object parser for the preset file. Returns false and
// writes a short reason to error. Does not throw.
bool load_drone_params_json(const std::string &json, DroneParams &out, std::string &error);

} // namespace yardfpv
